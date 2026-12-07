"""
ZOMBIE APOCALYPSE SURVIVAL MANAGEMENT SYSTEM (ZASMS)
Flask backend  -  run with:  python app.py
"""
import csv
import io
import os
import secrets
import time
from contextlib import contextmanager
from datetime import date, datetime
from decimal import Decimal
from functools import wraps  # noqa: F401  (kept for beginners extending the app)

import mysql.connector
from mysql.connector import pooling
from flask import (Flask, Response, jsonify, redirect, render_template,
                   request, session, url_for)
from flask.json.provider import DefaultJSONProvider
from werkzeug.security import check_password_hash, generate_password_hash

from config import Config

# ----------------------------------------------------------------------------
# App setup
# ----------------------------------------------------------------------------
app = Flask(__name__)
app.config.from_object(Config)


class ZasmsJSON(DefaultJSONProvider):
    """Serialise DATE / DATETIME / DECIMAL values coming out of MySQL."""

    @staticmethod
    def default(o):
        if isinstance(o, datetime):
            return o.strftime("%Y-%m-%d %H:%M:%S")
        if isinstance(o, date):
            return o.isoformat()
        if isinstance(o, Decimal):
            return float(o)
        return DefaultJSONProvider.default(o)


app.json = ZasmsJSON(app)


# ----------------------------------------------------------------------------
# Database helpers (connection pool + parameterised queries ONLY)
# ----------------------------------------------------------------------------
_pool = None


def get_pool():
    global _pool
    if _pool is None:
        _pool = pooling.MySQLConnectionPool(
            pool_name="zasms_pool", pool_size=Config.DB_POOL_SIZE, **Config.DB)
    return _pool


@contextmanager
def db():
    conn = get_pool().get_connection()
    try:
        yield conn
    finally:
        conn.close()  # returns the connection to the pool


def q(sql, params=(), one=False):
    """SELECT helper -> list of dicts (or a single dict / None)."""
    with db() as conn:
        cur = conn.cursor(dictionary=True)
        try:
            cur.execute(sql, params)
            rows = cur.fetchall()
        finally:
            cur.close()
    if one:
        return rows[0] if rows else None
    return rows


def x(sql, params=()):
    """INSERT / UPDATE / DELETE / CALL helper -> (lastrowid, rowcount)."""
    with db() as conn:
        cur = conn.cursor()
        try:
            cur.execute(sql, params)
            return cur.lastrowid, cur.rowcount
        finally:
            cur.close()


# ----------------------------------------------------------------------------
# Errors
# ----------------------------------------------------------------------------
class ApiError(Exception):
    def __init__(self, message, status=400):
        super().__init__(message)
        self.message, self.status = message, status


@app.errorhandler(ApiError)
def handle_api_error(e):
    return jsonify(error=e.message), e.status


DB_MESSAGES = {
    1062: "Duplicate entry - this record (or assignment) already exists.",
    1451: "Cannot delete: other records still depend on this one. Reassign or remove them first.",
    1452: "Invalid reference: the related record does not exist.",
    3819: "Rejected by a database constraint (e.g. negative stock or invalid range).",
    4025: "Rejected by a database constraint (e.g. negative stock or invalid range).",
    1048: "A required field is missing.",
    1406: "A value is too long for its field.",
    2003: "Cannot reach the database server. Check your .env settings and that MySQL is running.",
    1045: "Database login failed. Check DB_USER / DB_PASSWORD in your .env file.",
    1049: "Database not found. Run database/schema.sql first.",
}


@app.errorhandler(mysql.connector.Error)
def handle_db_error(e):
    errno = getattr(e, "errno", None)
    if errno == 1644 or getattr(e, "sqlstate", None) == "45000":  # SIGNAL from triggers/procs
        return jsonify(error=e.msg), 400
    if errno in DB_MESSAGES:
        return jsonify(error=DB_MESSAGES[errno]), 400 if errno < 2000 else 503
    app.logger.exception("Database error")
    return jsonify(error="Database error. See the server log for details."), 500


@app.after_request
def security_headers(resp):
    resp.headers["X-Content-Type-Options"] = "nosniff"
    resp.headers["X-Frame-Options"] = "DENY"
    resp.headers["Referrer-Policy"] = "same-origin"
    if request.path.startswith("/api/"):
        resp.headers["Cache-Control"] = "no-store"
    return resp


# ----------------------------------------------------------------------------
# Authentication, sessions & CSRF
# ----------------------------------------------------------------------------
PUBLIC_ENDPOINTS = {"login", "static"}
_failed = {}  # ip -> (count, first_failure_time) : tiny brute-force guard


def _locked(ip):
    c = _failed.get(ip)
    if not c:
        return False
    if time.time() - c[1] > 300:
        _failed.pop(ip, None)
        return False
    return c[0] >= 5


@app.before_request
def guard():
    if request.endpoint in PUBLIC_ENDPOINTS or request.endpoint is None:
        return None
    if "user_id" not in session:
        if request.path.startswith("/api/"):
            return jsonify(error="Authentication required."), 401
        return redirect(url_for("login"))
    if request.method in ("POST", "PUT", "PATCH", "DELETE"):
        token = request.headers.get("X-CSRF-Token") or request.form.get("csrf_token", "")
        if not token or not secrets.compare_digest(token, session.get("csrf", "")):
            return jsonify(error="Invalid or missing CSRF token. Reload the page."), 403
    return None


@app.context_processor
def inject_globals():
    return dict(csrf_token=session.get("csrf", ""), current_user=session.get("full_name", ""),
                role=session.get("role", ""))


@app.route("/login", methods=["GET", "POST"])
def login():
    if request.method == "GET":
        session.setdefault("csrf", secrets.token_hex(16))
        return render_template("login.html", error=None)

    ip = request.remote_addr or "?"
    token = request.form.get("csrf_token", "")
    if not token or not secrets.compare_digest(token, session.get("csrf", "")):
        return render_template("login.html", error="Session expired. Please try again."), 400
    if _locked(ip):
        return render_template("login.html", error="Too many failed attempts. Wait 5 minutes."), 429

    username = request.form.get("username", "").strip()
    password = request.form.get("password", "")
    user = q("SELECT * FROM command_users WHERE username = %s", (username,), one=True)
    if user and check_password_hash(user["password_hash"], password):
        _failed.pop(ip, None)
        session.clear()
        session.permanent = True
        session.update(user_id=user["user_id"], username=user["username"],
                       full_name=user["full_name"], role=user["role"],
                       csrf=secrets.token_hex(16))
        return redirect(url_for("dashboard"))

    cnt, first = _failed.get(ip, (0, time.time()))
    _failed[ip] = (cnt + 1, first)
    return render_template("login.html", error="Invalid credentials."), 401


@app.post("/logout")
def logout():
    session.clear()
    return redirect(url_for("login"))


def bootstrap_admin():
    """Create the first admin account (hashed password) if none exists."""
    try:
        if q("SELECT COUNT(*) AS n FROM command_users", one=True)["n"] == 0:
            x("INSERT INTO command_users (username, password_hash, full_name, role) VALUES (%s,%s,%s,%s)",
              (Config.ADMIN_USER, generate_password_hash(Config.ADMIN_PASSWORD),
               "Commander Admin", "Commander"))
            print(f"[ZASMS] First-run admin created: '{Config.ADMIN_USER}'. Change the password!")
    except mysql.connector.Error as err:
        print(f"[ZASMS] Could not bootstrap admin ({err}). Did you run database/schema.sql?")


# ----------------------------------------------------------------------------
# Validation helpers
# ----------------------------------------------------------------------------
def F(kind, req=True, **kw):
    return dict(kind=kind, req=req, **kw)


def clean(spec, data):
    """Validate + normalise a JSON payload against an entity spec."""
    out = {}
    for name, f in spec["fields"].items():
        v = data.get(name)
        label = name.replace("_", " ").title()
        if v is None or (isinstance(v, str) and v.strip() == ""):
            if f["req"]:
                raise ApiError(f"{label} is required.")
            out[name] = None
            continue
        kind = f["kind"]
        if kind == "str":
            v = str(v).strip()
            if len(v) > f.get("max", 100):
                raise ApiError(f"{label} must be at most {f.get('max', 100)} characters.")
        elif kind in ("int", "fk"):
            try:
                v = int(v)
            except (TypeError, ValueError):
                raise ApiError(f"{label} must be a whole number.")
            lo, hi = f.get("min", 0 if kind == "fk" else -2**31), f.get("max", 2**31 - 1)
            if not lo <= v <= hi:
                raise ApiError(f"{label} must be between {lo} and {hi}.")
        elif kind == "enum":
            if v not in f["choices"]:
                raise ApiError(f"{label} must be one of: {', '.join(f['choices'])}.")
        elif kind == "date":
            try:
                datetime.strptime(str(v), "%Y-%m-%d")
            except ValueError:
                raise ApiError(f"{label} must be a valid date (YYYY-MM-DD).")
            v = str(v)
        out[name] = v
    return out


def to_int(value, label, lo=1, hi=1_000_000):
    try:
        n = int(value)
    except (TypeError, ValueError):
        raise ApiError(f"{label} must be a whole number.")
    if not lo <= n <= hi:
        raise ApiError(f"{label} must be between {lo} and {hi}.")
    return n


# ----------------------------------------------------------------------------
# Entity specifications (drive the generic CRUD + list/search/filter/paging)
# ----------------------------------------------------------------------------
GENDERS = ["Male", "Female", "Other"]
EXPERIENCE = ["Novice", "Intermediate", "Expert", "Veteran"]
HEALTH = ["Healthy", "Injured", "Infected", "Critical", "Recovering"]
SECURITY = ["Low", "Medium", "High", "Maximum"]
SHELTER_STATUS = ["Active", "Full", "Compromised", "Abandoned"]
CATEGORIES = ["Food", "Water", "Medicine", "Weapons", "Fuel", "Equipment"]
TEAM_TYPES = ["Scavenger", "Medical", "Combat", "Recon", "Engineering", "Rescue"]
MEMBER_ROLES = ["Leader", "Medic", "Scout", "Fighter", "Engineer", "Support"]
MISSION_TYPES = ["Supply Run", "Rescue", "Reconnaissance", "Medical Supply",
                 "Fortification", "Extermination", "Evacuation"]
PRIORITIES = ["Low", "Medium", "High", "Critical"]
MISSION_STATUS = ["Planned", "In Progress", "Completed", "Failed", "Aborted"]
ASSIGN_STATUS = ["Assigned", "In Progress", "Completed", "Failed"]
INFECTION = ["None", "Low", "Moderate", "High", "Critical"]
MED_STATUS = ["Under Treatment", "Stable", "Critical", "Recovered", "Quarantined"]
TX_TYPES = ["Collection", "Consumption", "Transfer In", "Transfer Out"]


def validate_team(data, current_id=None):
    leader = data.get("leader_id")
    if leader:
        if not q("SELECT 1 AS ok FROM Survivors WHERE survivor_id=%s", (leader,), one=True):
            raise ApiError("Selected leader does not exist.")
        row = q("SELECT team_id FROM Team_Members WHERE survivor_id=%s", (leader,), one=True)
        if row and row["team_id"] != current_id:
            raise ApiError("This survivor already belongs to another team and cannot lead this one.")


def after_team_save(team_id, data):
    leader = data.get("leader_id")
    if leader is None:
        x("UPDATE Team_Members SET member_role='Support' WHERE team_id=%s AND member_role='Leader'", (team_id,))
        return
    if q("SELECT 1 AS ok FROM Team_Members WHERE survivor_id=%s", (leader,), one=True):
        x("UPDATE Team_Members SET member_role='Leader' WHERE survivor_id=%s", (leader,))
    else:
        x("INSERT INTO Team_Members (team_id, survivor_id, assigned_date, member_role) "
          "VALUES (%s,%s,CURDATE(),'Leader')", (team_id, leader))
    x("UPDATE Team_Members SET member_role='Support' "
      "WHERE team_id=%s AND member_role='Leader' AND survivor_id<>%s", (team_id, leader))


def validate_mission(data, current_id=None):
    if data.get("end_date") and data["end_date"] < data["start_date"]:
        raise ApiError("End date cannot be earlier than the start date.")


ENTITIES = {
    "survivors": dict(
        table="Survivors", pk="survivor_id", label="Survivor",
        fields=dict(
            full_name=F("str", max=100), age=F("int", min=0, max=120), gender=F("enum", choices=GENDERS),
            contact_number=F("str", False, max=30), skill=F("str", max=50),
            experience_level=F("enum", choices=EXPERIENCE), shelter_id=F("fk", False),
            health_status=F("enum", choices=HEALTH), joining_date=F("date")),
        list_sql="""SELECT s.survivor_id, s.full_name, s.age, s.gender, s.contact_number, s.skill,
                           s.experience_level, s.shelter_id, sh.shelter_name, s.health_status, s.joining_date,
                           (SELECT t.team_name FROM Team_Members tm
                              JOIN Survival_Teams t ON t.team_id = tm.team_id
                             WHERE tm.survivor_id = s.survivor_id) AS team_name
                    FROM Survivors s LEFT JOIN Shelters sh ON sh.shelter_id = s.shelter_id""",
        search=["full_name", "skill", "shelter_name", "contact_number"],
        filters=["skill", "health_status", "shelter_id"], order="survivor_id DESC"),
    "shelters": dict(
        table="Shelters", pk="shelter_id", label="Shelter",
        fields=dict(
            shelter_name=F("str", max=100), location=F("str", max=150), capacity=F("int", min=1, max=100000),
            security_level=F("enum", choices=SECURITY), shelter_status=F("enum", choices=SHELTER_STATUS)),
        list_sql="""SELECT sh.shelter_id, sh.shelter_name, sh.location, sh.capacity, sh.current_population,
                           sh.capacity - sh.current_population AS free_slots,
                           ROUND(sh.current_population * 100 / sh.capacity, 1) AS occupancy_pct,
                           sh.security_level, sh.shelter_status FROM Shelters sh""",
        search=["shelter_name", "location"], filters=["shelter_status", "security_level"], order="shelter_id"),
    "resources": dict(
        table="Resources", pk="resource_id", label="Resource",
        fields=dict(
            resource_name=F("str", max=100), resource_category=F("enum", choices=CATEGORIES),
            unit=F("str", max=20), minimum_stock_level=F("int", min=0, max=10_000_000)),
        list_sql="""SELECT r.resource_id, r.resource_name, r.resource_category, r.unit, r.minimum_stock_level,
                           COALESCE((SELECT SUM(i.available_quantity) FROM Resource_Inventory i
                                      WHERE i.resource_id = r.resource_id), 0) AS total_stock
                    FROM Resources r""",
        search=["resource_name", "unit"], filters=["resource_category"], order="resource_category, resource_name"),
    "teams": dict(
        table="Survival_Teams", pk="team_id", label="Team",
        fields=dict(
            team_name=F("str", max=100), team_type=F("enum", choices=TEAM_TYPES),
            leader_id=F("fk", False), shelter_id=F("fk")),
        validate=validate_team, after_save=after_team_save,
        list_sql="""SELECT t.team_id, t.team_name, t.team_type, t.leader_id, sv.full_name AS leader_name,
                           t.shelter_id, sh.shelter_name,
                           (SELECT COUNT(*) FROM Team_Members m WHERE m.team_id = t.team_id) AS member_count,
                           (SELECT COUNT(*) FROM Mission_Assignments ma
                             WHERE ma.team_id = t.team_id AND ma.completion_status = 'Completed') AS missions_completed
                    FROM Survival_Teams t
                    LEFT JOIN Survivors sv ON sv.survivor_id = t.leader_id
                    JOIN Shelters sh ON sh.shelter_id = t.shelter_id""",
        search=["team_name", "leader_name", "shelter_name"], filters=["team_type", "shelter_id"], order="team_id"),
    "missions": dict(
        table="Missions", pk="mission_id", label="Mission",
        fields=dict(
            mission_name=F("str", max=150), mission_type=F("enum", choices=MISSION_TYPES),
            mission_location=F("str", max=150), priority=F("enum", choices=PRIORITIES),
            start_date=F("date"), end_date=F("date", False),
            mission_status=F("enum", choices=MISSION_STATUS), outcome=F("str", False, max=2000)),
        validate=validate_mission,
        list_sql="""SELECT m.mission_id, m.mission_name, m.mission_type, m.mission_location, m.priority,
                           m.start_date, m.end_date, m.mission_status, m.outcome,
                           (SELECT GROUP_CONCAT(t.team_name ORDER BY t.team_name SEPARATOR ', ')
                              FROM Mission_Assignments ma JOIN Survival_Teams t ON t.team_id = ma.team_id
                             WHERE ma.mission_id = m.mission_id) AS assigned_teams
                    FROM Missions m""",
        search=["mission_name", "mission_location", "assigned_teams"],
        filters=["mission_status", "priority", "mission_type"], order="start_date DESC, mission_id DESC"),
    "medical": dict(
        table="Medical_Records", pk="medical_id", label="Medical record",
        fields=dict(
            survivor_id=F("fk"), injury_type=F("str", max=120), infection_level=F("enum", choices=INFECTION),
            treatment=F("str", False, max=2000), medical_status=F("enum", choices=MED_STATUS),
            recorded_date=F("date")),
        list_sql="""SELECT md.medical_id, md.survivor_id, sv.full_name, sh.shelter_name, md.injury_type,
                           md.infection_level, md.treatment, md.medical_status, md.recorded_date
                    FROM Medical_Records md
                    JOIN Survivors sv ON sv.survivor_id = md.survivor_id
                    LEFT JOIN Shelters sh ON sh.shelter_id = sv.shelter_id""",
        search=["full_name", "injury_type", "treatment"],
        filters=["medical_status", "infection_level"], order="recorded_date DESC, medical_id DESC"),
    # ---- read-only listings (changed only through the transaction engine) ----
    "inventory": dict(
        readonly=True,
        list_sql="""SELECT i.inventory_id, sh.shelter_id, sh.shelter_name, r.resource_id, r.resource_name,
                           r.resource_category, r.unit, i.available_quantity, r.minimum_stock_level,
                           fn_stock_status(i.available_quantity, r.minimum_stock_level) AS stock_status,
                           i.last_updated
                    FROM Resource_Inventory i
                    JOIN Shelters sh ON sh.shelter_id = i.shelter_id
                    JOIN Resources r ON r.resource_id = i.resource_id""",
        search=["shelter_name", "resource_name"],
        filters=["shelter_id", "resource_category", "stock_status"], order="shelter_name, resource_name"),
    "transactions": dict(
        readonly=True,
        list_sql="""SELECT t.transaction_id, t.shelter_id, sh.shelter_name, t.resource_id, r.resource_name,
                           r.resource_category, r.unit, t.transaction_type, t.quantity,
                           t.transaction_date, t.description
                    FROM Resource_Transactions t
                    JOIN Shelters sh ON sh.shelter_id = t.shelter_id
                    JOIN Resources r ON r.resource_id = t.resource_id""",
        search=["shelter_name", "resource_name", "description"],
        filters=["shelter_id", "transaction_type", "resource_category"], order="transaction_date DESC, transaction_id DESC"),
}
CRUD = [k for k, v in ENTITIES.items() if not v.get("readonly")]
ALL_ENT = list(ENTITIES)


@app.get(f"/api/<any({','.join(ALL_ENT)}):entity>")
def list_entity(entity):
    spec = ENTITIES[entity]
    where, params = [], []
    text = request.args.get("q", "").strip()
    if text and spec.get("search"):
        where.append("(" + " OR ".join(f"{c} LIKE %s" for c in spec["search"]) + ")")
        params += [f"%{text}%"] * len(spec["search"])
    for name in spec.get("filters", []):
        v = request.args.get(name, "").strip()
        if v:
            where.append(f"{name} = %s")
            params.append(v)
    wsql = (" WHERE " + " AND ".join(where)) if where else ""
    page = to_int(request.args.get("page", 1), "Page", 1, 100000)
    per = to_int(request.args.get("per_page", 10), "Page size", 1, 100)
    total = q(f"SELECT COUNT(*) AS n FROM ({spec['list_sql']}) x{wsql}", params, one=True)["n"]
    rows = q(f"SELECT * FROM ({spec['list_sql']}) x{wsql} ORDER BY {spec['order']} LIMIT %s OFFSET %s",
             params + [per, (page - 1) * per])
    return jsonify(rows=rows, total=total, page=page, per_page=per)


@app.post(f"/api/<any({','.join(CRUD)}):entity>")
def create_entity(entity):
    spec = ENTITIES[entity]
    data = clean(spec, request.get_json(silent=True) or {})
    if spec.get("validate"):
        spec["validate"](data)
    cols = ", ".join(data)
    new_id, _ = x(f"INSERT INTO {spec['table']} ({cols}) VALUES ({', '.join(['%s'] * len(data))})",
                  list(data.values()))
    if spec.get("after_save"):
        spec["after_save"](new_id, data)
    return jsonify(id=new_id, message=f"{spec['label']} created."), 201


@app.put(f"/api/<any({','.join(CRUD)}):entity>/<int:rid>")
def update_entity(entity, rid):
    spec = ENTITIES[entity]
    data = clean(spec, request.get_json(silent=True) or {})
    if spec.get("validate"):
        spec["validate"](data, rid)
    sets = ", ".join(f"{c} = %s" for c in data)
    _, n = x(f"UPDATE {spec['table']} SET {sets} WHERE {spec['pk']} = %s", list(data.values()) + [rid])
    if n == 0 and not q(f"SELECT 1 AS ok FROM {spec['table']} WHERE {spec['pk']}=%s", (rid,), one=True):
        raise ApiError(f"{spec['label']} not found.", 404)
    if spec.get("after_save"):
        spec["after_save"](rid, data)
    return jsonify(message=f"{spec['label']} updated.")


@app.delete(f"/api/<any({','.join(CRUD)}):entity>/<int:rid>")
def delete_entity(entity, rid):
    spec = ENTITIES[entity]
    _, n = x(f"DELETE FROM {spec['table']} WHERE {spec['pk']} = %s", (rid,))
    if n == 0:
        raise ApiError(f"{spec['label']} not found.", 404)
    return jsonify(message=f"{spec['label']} deleted.")


# ----------------------------------------------------------------------------
# Detail views
# ----------------------------------------------------------------------------
@app.get("/api/survivors/<int:rid>/profile")
def survivor_profile(rid):
    s = q("""SELECT s.*, sh.shelter_name, sh.location AS shelter_location FROM Survivors s
             LEFT JOIN Shelters sh ON sh.shelter_id = s.shelter_id WHERE s.survivor_id = %s""", (rid,), one=True)
    if not s:
        raise ApiError("Survivor not found.", 404)
    team = q("""SELECT t.team_id, t.team_name, t.team_type, tm.member_role, tm.assigned_date
                FROM Team_Members tm JOIN Survival_Teams t ON t.team_id = tm.team_id
                WHERE tm.survivor_id = %s""", (rid,), one=True)
    medical = q("SELECT * FROM Medical_Records WHERE survivor_id=%s ORDER BY recorded_date DESC, medical_id DESC", (rid,))
    missions = q("""SELECT m.mission_name, m.mission_status, ma.completion_status
                    FROM Team_Members tm
                    JOIN Mission_Assignments ma ON ma.team_id = tm.team_id
                    JOIN Missions m ON m.mission_id = ma.mission_id
                    WHERE tm.survivor_id = %s ORDER BY m.start_date DESC""", (rid,))
    return jsonify(survivor=s, team=team, medical=medical, missions=missions)


@app.get("/api/shelters/<int:rid>/detail")
def shelter_detail(rid):
    sh = q("SELECT * FROM vw_shelter_status WHERE shelter_id=%s", (rid,), one=True)
    if not sh:
        raise ApiError("Shelter not found.", 404)
    residents = q("""SELECT survivor_id, full_name, skill, health_status FROM Survivors
                     WHERE shelter_id=%s ORDER BY full_name""", (rid,))
    stock = q("""SELECT r.resource_name, r.unit, i.available_quantity, r.minimum_stock_level,
                        fn_stock_status(i.available_quantity, r.minimum_stock_level) AS stock_status
                 FROM Resource_Inventory i JOIN Resources r ON r.resource_id=i.resource_id
                 WHERE i.shelter_id=%s ORDER BY r.resource_category, r.resource_name""", (rid,))
    return jsonify(shelter=sh, residents=residents, stock=stock)


@app.get("/api/teams/<int:rid>/detail")
def team_detail(rid):
    t = q("""SELECT t.*, sh.shelter_name, sv.full_name AS leader_name FROM Survival_Teams t
             JOIN Shelters sh ON sh.shelter_id=t.shelter_id
             LEFT JOIN Survivors sv ON sv.survivor_id=t.leader_id WHERE t.team_id=%s""", (rid,), one=True)
    if not t:
        raise ApiError("Team not found.", 404)
    members = q("""SELECT s.survivor_id, s.full_name, s.skill, s.health_status, tm.member_role, tm.assigned_date
                   FROM Team_Members tm JOIN Survivors s ON s.survivor_id=tm.survivor_id
                   WHERE tm.team_id=%s ORDER BY tm.member_role='Leader' DESC, s.full_name""", (rid,))
    missions = q("""SELECT m.mission_name, m.priority, ma.completion_status FROM Mission_Assignments ma
                    JOIN Missions m ON m.mission_id=ma.mission_id WHERE ma.team_id=%s
                    ORDER BY m.start_date DESC""", (rid,))
    return jsonify(team=t, members=members, missions=missions)


@app.get("/api/missions/<int:rid>/detail")
def mission_detail(rid):
    m = q("SELECT * FROM Missions WHERE mission_id=%s", (rid,), one=True)
    if not m:
        raise ApiError("Mission not found.", 404)
    asg = q("""SELECT ma.assignment_id, t.team_id, t.team_name, t.team_type, ma.assigned_date, ma.completion_status
               FROM Mission_Assignments ma JOIN Survival_Teams t ON t.team_id=ma.team_id
               WHERE ma.mission_id=%s ORDER BY t.team_name""", (rid,))
    return jsonify(mission=m, assignments=asg)


@app.get("/api/medical/survivor/<int:sid>")
def medical_history(sid):
    return jsonify(rows=q("""SELECT * FROM Medical_Records WHERE survivor_id=%s
                             ORDER BY recorded_date DESC, medical_id DESC""", (sid,)))


@app.post("/api/survivors/<int:rid>/assign-shelter")
def assign_shelter(rid):
    sid = to_int((request.get_json(silent=True) or {}).get("shelter_id"), "Shelter", 1, 2**31 - 1)
    if not q("SELECT 1 AS ok FROM Survivors WHERE survivor_id=%s", (rid,), one=True):
        raise ApiError("Survivor not found.", 404)
    x("UPDATE Survivors SET shelter_id=%s WHERE survivor_id=%s", (sid, rid))  # triggers enforce capacity
    return jsonify(message="Survivor reassigned. Shelter populations updated.")


# ----------------------------------------------------------------------------
# Team membership
# ----------------------------------------------------------------------------
@app.post("/api/teams/<int:tid>/members")
def add_member(tid):
    body = request.get_json(silent=True) or {}
    sid = to_int(body.get("survivor_id"), "Survivor", 1, 2**31 - 1)
    role = body.get("member_role", "Support")
    if role not in MEMBER_ROLES:
        raise ApiError("Invalid member role.")
    if not q("SELECT 1 AS ok FROM Survival_Teams WHERE team_id=%s", (tid,), one=True):
        raise ApiError("Team not found.", 404)
    existing = q("""SELECT t.team_name FROM Team_Members tm JOIN Survival_Teams t ON t.team_id=tm.team_id
                    WHERE tm.survivor_id=%s""", (sid,), one=True)
    if existing:
        raise ApiError(f"Survivor is already assigned to '{existing['team_name']}'. Remove them first.")
    if role == "Leader":
        raise ApiError("Set the team leader by editing the team.")
    x("INSERT INTO Team_Members (team_id, survivor_id, assigned_date, member_role) VALUES (%s,%s,CURDATE(),%s)",
      (tid, sid, role))
    return jsonify(message="Member added."), 201


@app.delete("/api/teams/<int:tid>/members/<int:sid>")
def remove_member(tid, sid):
    _, n = x("DELETE FROM Team_Members WHERE team_id=%s AND survivor_id=%s", (tid, sid))
    if n == 0:
        raise ApiError("Membership not found.", 404)
    x("UPDATE Survival_Teams SET leader_id=NULL WHERE team_id=%s AND leader_id=%s", (tid, sid))
    return jsonify(message="Member removed.")


# ----------------------------------------------------------------------------
# Missions: assignments & closing
# ----------------------------------------------------------------------------
@app.post("/api/missions/<int:mid>/assign")
def assign_team(mid):
    body = request.get_json(silent=True) or {}
    tid = to_int(body.get("team_id"), "Team", 1, 2**31 - 1)
    m = q("SELECT mission_status FROM Missions WHERE mission_id=%s", (mid,), one=True)
    if not m:
        raise ApiError("Mission not found.", 404)
    if m["mission_status"] in ("Completed", "Failed", "Aborted"):
        raise ApiError("This mission is closed; teams can no longer be assigned.")
    x("INSERT INTO Mission_Assignments (mission_id, team_id, assigned_date) VALUES (%s,%s,CURDATE())", (mid, tid))
    return jsonify(message="Team assigned to mission."), 201


@app.put("/api/assignments/<int:aid>")
def update_assignment(aid):
    status = (request.get_json(silent=True) or {}).get("completion_status")
    if status not in ASSIGN_STATUS:
        raise ApiError("Invalid assignment status.")
    a = q("SELECT mission_id FROM Mission_Assignments WHERE assignment_id=%s", (aid,), one=True)
    if not a:
        raise ApiError("Assignment not found.", 404)
    x("UPDATE Mission_Assignments SET completion_status=%s WHERE assignment_id=%s", (status, aid))
    if status == "In Progress":  # progress on a planned mission starts the mission
        x("UPDATE Missions SET mission_status='In Progress' WHERE mission_id=%s AND mission_status='Planned'",
          (a["mission_id"],))
    return jsonify(message="Assignment updated.")


@app.delete("/api/assignments/<int:aid>")
def delete_assignment(aid):
    _, n = x("DELETE FROM Mission_Assignments WHERE assignment_id=%s", (aid,))
    if n == 0:
        raise ApiError("Assignment not found.", 404)
    return jsonify(message="Assignment removed.")


@app.post("/api/missions/<int:mid>/close")
def close_mission(mid):
    body = request.get_json(silent=True) or {}
    status = body.get("status")
    outcome = (body.get("outcome") or "").strip()
    if status not in ("Completed", "Failed", "Aborted"):
        raise ApiError("Status must be Completed, Failed or Aborted.")
    if not outcome or len(outcome) > 2000:
        raise ApiError("Please describe the mission outcome (max 2000 characters).")
    x("CALL sp_close_mission(%s, %s, %s)", (mid, status, outcome))   # atomic stored procedure
    return jsonify(message=f"Mission marked as {status}.")


# ----------------------------------------------------------------------------
# Resource engine: collection / consumption / transfer
# ----------------------------------------------------------------------------
@app.post("/api/transactions/record")
def record_transaction():
    b = request.get_json(silent=True) or {}
    ttype = b.get("transaction_type")
    if ttype not in ("Collection", "Consumption"):
        raise ApiError("Type must be Collection or Consumption (use Transfer for movements).")
    shelter = to_int(b.get("shelter_id"), "Shelter", 1, 2**31 - 1)
    resource = to_int(b.get("resource_id"), "Resource", 1, 2**31 - 1)
    qty = to_int(b.get("quantity"), "Quantity")
    desc = (b.get("description") or "").strip()[:255] or None
    x("""INSERT INTO Resource_Transactions (shelter_id, resource_id, transaction_type, quantity, description)
         VALUES (%s,%s,%s,%s,%s)""", (shelter, resource, ttype, qty, desc))   # triggers update inventory
    inv = q("""SELECT i.available_quantity, r.minimum_stock_level, r.resource_name,
                      fn_stock_status(i.available_quantity, r.minimum_stock_level) AS st
               FROM Resource_Inventory i JOIN Resources r ON r.resource_id=i.resource_id
               WHERE i.shelter_id=%s AND i.resource_id=%s""", (shelter, resource), one=True)
    msg = f"{ttype} recorded. Stock is now {inv['available_quantity']}."
    warning = inv["st"] != "OK"
    if warning:
        msg += f" WARNING: {inv['resource_name']} is {inv['st']} (minimum {inv['minimum_stock_level']})."
    return jsonify(message=msg, warning=warning), 201


@app.post("/api/transactions/transfer")
def transfer():
    b = request.get_json(silent=True) or {}
    src = to_int(b.get("from_shelter"), "Source shelter", 1, 2**31 - 1)
    dst = to_int(b.get("to_shelter"), "Destination shelter", 1, 2**31 - 1)
    res = to_int(b.get("resource_id"), "Resource", 1, 2**31 - 1)
    qty = to_int(b.get("quantity"), "Quantity")
    note = (b.get("note") or "").strip()[:100]
    x("CALL sp_transfer_resource(%s,%s,%s,%s,%s)", (src, dst, res, qty, note))  # one DB transaction
    return jsonify(message="Transfer completed. Both inventories updated."), 201


# ----------------------------------------------------------------------------
# Lookups, dashboard, alerts
# ----------------------------------------------------------------------------
LOOKUPS = {
    "shelters": "SELECT shelter_id AS value, shelter_name AS label FROM Shelters ORDER BY shelter_name",
    "survivors": "SELECT survivor_id AS value, CONCAT(full_name,' (',skill,')') AS label FROM Survivors ORDER BY full_name",
    "unassigned": """SELECT s.survivor_id AS value, CONCAT(s.full_name,' (',s.skill,')') AS label FROM Survivors s
                     LEFT JOIN Team_Members tm ON tm.survivor_id=s.survivor_id
                     WHERE tm.team_member_id IS NULL ORDER BY s.full_name""",
    "resources": "SELECT resource_id AS value, CONCAT(resource_name,' [',unit,']') AS label FROM Resources ORDER BY resource_name",
    "teams": "SELECT team_id AS value, team_name AS label FROM Survival_Teams ORDER BY team_name",
    "skills": "SELECT DISTINCT skill AS value, skill AS label FROM Survivors ORDER BY skill",
}


@app.get("/api/lookup/<name>")
def lookup(name):
    if name not in LOOKUPS:
        raise ApiError("Unknown lookup.", 404)
    return jsonify(q(LOOKUPS[name]))


@app.get("/api/dashboard")
def dashboard_data():
    one = lambda sql: q(sql, one=True)["n"]  # noqa: E731
    stats = dict(
        total_survivors=one("SELECT COUNT(*) AS n FROM Survivors"),
        active_shelters=one("SELECT COUNT(*) AS n FROM Shelters WHERE shelter_status IN ('Active','Full')"),
        available_resources=one("SELECT COUNT(DISTINCT resource_id) AS n FROM Resource_Inventory WHERE available_quantity > 0"),
        active_teams=one("SELECT COUNT(DISTINCT team_id) AS n FROM Team_Members"),
        ongoing_missions=one("SELECT COUNT(*) AS n FROM Missions WHERE mission_status='In Progress'"),
        completed_missions=one("SELECT COUNT(*) AS n FROM Missions WHERE mission_status='Completed'"),
        infected_survivors=one("SELECT COUNT(*) AS n FROM Survivors WHERE health_status IN ('Infected','Critical')"),
        critical_alerts=one("SELECT COUNT(*) AS n FROM vw_low_stock WHERE severity='CRITICAL'"),
    )
    charts = dict(
        population=q("SELECT shelter_name, current_population, capacity FROM Shelters ORDER BY shelter_id"),
        resources=q("""SELECT r.resource_category AS category, SUM(i.available_quantity) AS total
                       FROM Resource_Inventory i JOIN Resources r ON r.resource_id=i.resource_id
                       GROUP BY r.resource_category ORDER BY r.resource_category"""),
        missions=q("SELECT mission_status AS status, COUNT(*) AS n FROM Missions GROUP BY mission_status"),
        consumption=q("""SELECT period, resource_category, total_consumed FROM vw_monthly_consumption
                         WHERE period >= CONCAT(YEAR(CURDATE() - INTERVAL 5 MONTH), '-',
                                                LPAD(MONTH(CURDATE() - INTERVAL 5 MONTH), 2, '0'))
                         ORDER BY period, resource_category"""),
        health=q("SELECT health_status AS status, COUNT(*) AS n FROM Survivors GROUP BY health_status"),
    )
    return jsonify(stats=stats, charts=charts)


@app.get("/api/alerts")
def alerts():
    out = []
    for r in q("SELECT * FROM vw_low_stock ORDER BY severity, stock_pct"):
        out.append(dict(level="critical" if r["severity"] == "CRITICAL" else "warning", kind="stock",
                        icon="fa-boxes-stacked",
                        title=f"{r['severity']} STOCK: {r['resource_name']}",
                        detail=f"{r['shelter_name']} has {r['available_quantity']} {r['unit']} "
                               f"(minimum {r['minimum_stock_level']})"))
    for r in q("SELECT * FROM vw_critical_medical ORDER BY medical_status='Critical' DESC, recorded_date DESC"):
        crit = r["medical_status"] == "Critical" or r["infection_level"] in ("High", "Critical")
        out.append(dict(level="critical" if crit else "warning", kind="medical", icon="fa-biohazard",
                        title=f"ZOMBIE THREAT: {r['full_name']}",
                        detail=f"{r['injury_type']} - infection {r['infection_level']} - {r['medical_status']}"
                               f" ({r['shelter_name'] or 'no shelter'})"))
    for r in q("SELECT * FROM Missions WHERE mission_status='In Progress' AND priority IN ('Critical','High')"):
        out.append(dict(level="warning", kind="mission", icon="fa-skull-crossbones",
                        title=f"DANGEROUS MISSION: {r['mission_name']}",
                        detail=f"{r['priority']} priority at {r['mission_location']}"))
    for r in q("SELECT * FROM vw_shelter_status WHERE occupancy_flag='OVERCROWDED'"):
        out.append(dict(level="warning", kind="shelter", icon="fa-people-roof",
                        title=f"OVERCROWDED: {r['shelter_name']}",
                        detail=f"{r['current_population']}/{r['capacity']} occupied ({r['occupancy_pct']}%)"))
    order = {"critical": 0, "warning": 1}
    out.sort(key=lambda a: order[a["level"]])
    return jsonify(alerts=out[:40],
                   counts=dict(critical=sum(a["level"] == "critical" for a in out),
                               warning=sum(a["level"] == "warning" for a in out)))


# ----------------------------------------------------------------------------
# Reports (JSON + CSV export)
# ----------------------------------------------------------------------------
REPORTS = {
    "shelter_population": ("Survivors per Shelter", """
        SELECT shelter_name, location, capacity, current_population, available_slots, occupancy_pct,
               occupancy_flag, shelter_status FROM vw_shelter_status ORDER BY occupancy_pct DESC"""),
    "resource_distribution": ("Resource Distribution", """
        SELECT r.resource_category, r.resource_name, r.unit, COALESCE(SUM(i.available_quantity),0) AS total_stock,
               r.minimum_stock_level, COUNT(DISTINCT i.shelter_id) AS shelters_stocked
        FROM Resources r LEFT JOIN Resource_Inventory i ON i.resource_id = r.resource_id
        GROUP BY r.resource_id, r.resource_category, r.resource_name, r.unit, r.minimum_stock_level
        ORDER BY r.resource_category, r.resource_name"""),
    "consumption_history": ("Resource Consumption History", """
        SELECT CONCAT(YEAR(t.transaction_date),'-',LPAD(MONTH(t.transaction_date),2,'0')) AS period, sh.shelter_name, r.resource_category,
               r.resource_name, r.unit, SUM(t.quantity) AS consumed
        FROM Resource_Transactions t
        JOIN Shelters sh ON sh.shelter_id = t.shelter_id JOIN Resources r ON r.resource_id = t.resource_id
        WHERE t.transaction_type = 'Consumption'
        GROUP BY period, sh.shelter_id, sh.shelter_name,
                 r.resource_id, r.resource_category, r.resource_name, r.unit
        ORDER BY period DESC, consumed DESC"""),
    "mission_status": ("Completed vs Pending Missions", """
        SELECT mission_status, COUNT(*) AS missions,
               ROUND(COUNT(*) * 100 / (SELECT COUNT(*) FROM Missions), 1) AS pct_of_total
        FROM Missions GROUP BY mission_status ORDER BY missions DESC"""),
    "team_performance": ("Team Performance", """
        SELECT team_name, team_type, missions_assigned, missions_completed, missions_failed,
               missions_pending, success_rate_pct FROM vw_team_performance
        ORDER BY missions_completed DESC, missions_assigned DESC"""),
    "medical_stats": ("Medical Statistics", """
        SELECT medical_status, infection_level, COUNT(*) AS records,
               COUNT(DISTINCT survivor_id) AS survivors
        FROM Medical_Records GROUP BY medical_status, infection_level ORDER BY records DESC"""),
    "low_stock": ("Low-Stock Resources", """
        SELECT severity, shelter_name, resource_name, resource_category, available_quantity, unit,
               minimum_stock_level, stock_pct FROM vw_low_stock ORDER BY severity, stock_pct"""),
    "survival_status": ("Complete Survival Status Report", """
        SELECT 'Total survivors' AS metric, COUNT(*) AS value FROM Survivors
        UNION ALL SELECT 'Infected / critical survivors', COUNT(*) FROM Survivors WHERE health_status IN ('Infected','Critical')
        UNION ALL SELECT 'Active shelters', COUNT(*) FROM Shelters WHERE shelter_status IN ('Active','Full')
        UNION ALL SELECT 'Overcrowded shelters (>=90%)', COUNT(*) FROM Shelters WHERE current_population*100/capacity >= 90
        UNION ALL SELECT 'Survival teams', COUNT(*) FROM Survival_Teams
        UNION ALL SELECT 'Missions in progress', COUNT(*) FROM Missions WHERE mission_status='In Progress'
        UNION ALL SELECT 'Missions completed', COUNT(*) FROM Missions WHERE mission_status='Completed'
        UNION ALL SELECT 'Low-stock alerts', COUNT(*) FROM vw_low_stock
        UNION ALL SELECT 'Critical stock alerts', COUNT(*) FROM vw_low_stock WHERE severity='CRITICAL'"""),
}


def _csv_safe(v):
    """Neutralise spreadsheet formula injection in exported cells."""
    if isinstance(v, str) and v[:1] in ("=", "+", "-", "@"):
        return "'" + v
    return v


@app.get("/api/reports/<name>")
def report(name):
    if name not in REPORTS:
        raise ApiError("Unknown report.", 404)
    title, sql = REPORTS[name]
    rows = q(sql)
    cols = list(rows[0].keys()) if rows else []
    if request.args.get("format") == "csv":
        buf = io.StringIO()
        w = csv.writer(buf)
        w.writerow(cols)
        for r in rows:
            w.writerow([_csv_safe(r[c].isoformat() if isinstance(r[c], (date, datetime)) else r[c]) for c in cols])
        return Response(buf.getvalue(), mimetype="text/csv",
                        headers={"Content-Disposition": f"attachment; filename=zasms_{name}_{date.today()}.csv"})
    return jsonify(title=title, columns=cols, rows=rows)


# ----------------------------------------------------------------------------
# HTML pages (data is loaded through the API)
# ----------------------------------------------------------------------------
def page(template, active):
    return render_template(template, active=active)


@app.get("/")
def dashboard():
    return page("dashboard.html", "dashboard")


@app.get("/survivors")
def survivors_page():
    return page("survivors.html", "survivors")


@app.get("/shelters")
def shelters_page():
    return page("shelters.html", "shelters")


@app.get("/resources")
def resources_page():
    return page("resources.html", "resources")


@app.get("/teams")
def teams_page():
    return page("teams.html", "teams")


@app.get("/missions")
def missions_page():
    return page("missions.html", "missions")


@app.get("/medical")
def medical_page():
    return page("medical.html", "medical")


@app.get("/reports")
def reports_page():
    return render_template("reports.html", active="reports",
                           reports=[(k, v[0]) for k, v in REPORTS.items()])


if __name__ == "__main__":
    bootstrap_admin()
    app.run(host="127.0.0.1", port=int(os.getenv("PORT", "5001")),
            debug=os.getenv("FLASK_DEBUG") == "1")
