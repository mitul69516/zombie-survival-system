# ZASMS - Zombie Apocalypse Survival Management System

**Survive Together. Manage Resources. Rebuild Humanity.**

A database-driven survival command center: Flask + MySQL 8 + Chart.js, dark military UI.
Highlights: live inventory engine (triggers), zombie-threat alerts, shelter intelligence,
mission command, survival analytics, CSV exports.

## Project structure

```
zombie-survival-system/
├── app.py                  Flask app: auth, CSRF, REST API, reports, pages
├── config.py               Settings read from .env
├── create_admin.py         Create/reset login accounts
├── requirements.txt
├── .env.example            Copy to .env (never commit .env)
├── database/
│   ├── schema.sql          10 tables + users table, indexes, triggers, views, function, procedures
│   ├── sample_data.sql     8 shelters, 14 resources, 32 survivors, 7 teams, 16 missions, 23 medical, 130+ transactions
│   └── advanced_queries.sql  26 queries (JOINs, CTEs, window fn, subqueries, transactions)
├── templates/              base, login, dashboard, survivors, shelters, resources, teams, missions, medical, reports
└── static/ css/style.css · js/main.js (shared toolkit) · js/dashboard.js
```

## Installation on macOS

```bash
# 1. Tools (Homebrew: https://brew.sh)
brew install python mysql
brew services start mysql
mysql_secure_installation            # set a root password

# 2. Project
cd zombie-survival-system
python3 -m venv venv && source venv/bin/activate
pip install -r requirements.txt

# 3. Database (creates zombie_survival_db, tables, triggers, views, procedures, data)
mysql -u root -p < database/schema.sql
mysql -u root -p < database/sample_data.sql

# 4. A least-privilege application user (do not run the app as root)
mysql -u root -p -e "CREATE USER 'zasms_app'@'localhost' IDENTIFIED BY 'ChangeMe!123';
  GRANT SELECT,INSERT,UPDATE,DELETE,EXECUTE ON zombie_survival_db.* TO 'zasms_app'@'localhost';"

# 5. Configuration
cp .env.example .env
#   edit .env: SECRET_KEY (python3 -c "import secrets;print(secrets.token_hex(32))"), DB_USER, DB_PASSWORD

# 6. Run
python app.py        # http://127.0.0.1:5001
```

Login: user `admin`, password = `ZASMS_ADMIN_PASSWORD` from `.env` (default `Admin@12345`).
The first start creates the account with a hashed password. **Change it** (`python create_admin.py admin "Commander"`).
Port 5001 is used because macOS reserves 5000 for AirPlay Receiver.

**Troubleshooting:** error 1045 = wrong DB credentials in `.env`; 2003 = MySQL not running
(`brew services start mysql`); 1049 = run `schema.sql` first.

## How the live inventory works

| Action | What happens |
|---|---|
| Collection / Consumption | App inserts a row into `Resource_Transactions` |
| `BEFORE INSERT` trigger | Rejects Consumption / Transfer Out if stock would go negative |
| `AFTER INSERT` trigger | Upserts `Resource_Inventory` (+/-) |
| Transfer | `CALL sp_transfer_resource(...)` writes Transfer Out + Transfer In inside one `START TRANSACTION ... COMMIT` (rolls back on any error) |
| Safety net | `CHECK (available_quantity >= 0)`; ledger rows cannot be updated or deleted |

Other automation: shelter `current_population` is maintained by triggers on `Survivors` (with capacity checks);
`Survivors.health_status` follows the latest medical record; `sp_close_mission` closes a mission and settles all team assignments atomically.

## Security

Parameterised queries only (column names come from server-side whitelists) - hashed passwords (Werkzeug) -
server sessions with HttpOnly/SameSite cookies - CSRF token on every state-changing request - login lockout after 5 failures -
route protection (`before_request`) - server-side validation of every field - HTML escaping in the UI -
CSV formula-injection guard - credentials only in `.env`.

## Testing checklist (do this before your demo)

1. `SELECT shelter_name, current_population FROM Shelters;` matches `SELECT shelter_id, COUNT(*) FROM Survivors GROUP BY shelter_id;`
2. Run Q24 in `advanced_queries.sql` - it must return **0 rows** (ledger == inventory).
3. UI: Resources > Consumption of 999999 -> red toast "Insufficient stock".
4. UI: Transfer 10,000 units -> error, and no ledger row is created (rollback).
5. Add a 7th survivor to *Camp Hope* (full) -> rejected by trigger.
6. Add a survivor already in a team to another team -> duplicate rejected.
7. Close a mission -> its assignments become Completed/Failed automatically.
8. Reports > any tab > Export CSV.

> Note: the SQL was written for MySQL 8.0.16+ (CHECK constraints, CTE in views, window functions). Run the checklist once on your machine.

## Demonstration script (5 minutes)

1. Login -> dashboard: animated stats, 5 charts, threat feed. 2. Shelter Intel: show overcrowded shelters.
3. Resources: record consumption, watch inventory & bell alerts change; show a failed (negative) attempt; do a transfer.
4. Teams: add/remove a member, try a duplicate. 5. Missions: assign a team, close with an outcome.
6. Medical: add a record with infection `High` -> survivor becomes Infected automatically (trigger).
7. Reports -> CSV. 8. Open MySQL Workbench, run Q20/Q22/Q24.

## Viva questions and answers

**1. Why 3NF / how is the design normalised?** Every non-key attribute depends on the key only: shelter data lives once in `Shelters`; many-to-many relations (teams-survivors, missions-teams, shelters-resources) are resolved with `Team_Members`, `Mission_Assignments`, `Resource_Inventory`.

**2. How do you stop a survivor joining two teams?** `UNIQUE (survivor_id)` on `Team_Members`; the API also gives a friendly message. `UNIQUE (mission_id, team_id)` stops duplicate mission assignments.

**3. How is negative stock prevented?** Three layers: BEFORE INSERT trigger (clear message), `CHECK (available_quantity >= 0)`, and the app validates quantity > 0.

**4. Why a trigger instead of updating inventory in Python?** Consistency: any client (app, Workbench, script) gets the same rule, and the update is in the same statement-level transaction as the ledger row.

**5. Explain the transfer procedure.** It validates input, then in one transaction inserts Transfer Out and Transfer In. An EXIT HANDLER does `ROLLBACK` + `RESIGNAL`, so either both rows exist or neither (atomicity).

**6. ACID in this project?** Atomic: transfer/close-mission procedures. Consistent: constraints + triggers. Isolated: InnoDB row locks. Durable: InnoDB redo log.

**7. Which indexes and why?** FK columns (`shelter_id`, `team_id`...) for joins, `health_status`/`skill` for filters, `transaction_date` and `(shelter_id, resource_id)` for reports and the trigger look-up.

**8. View vs table?** A view stores no data; `vw_low_stock`, `vw_shelter_status`, `vw_team_performance` give reusable, always-current query logic.

**9. INNER vs LEFT vs RIGHT JOIN here?** INNER: survivors in a shelter (Q1). LEFT: survivors without a team (Q9). RIGHT: all resources even if never stocked (Q17).

**10. Where are CTEs and window functions used?** Q21/Q22 and `vw_critical_medical` (latest medical record per survivor); running stock with `SUM() OVER (PARTITION BY ...)`.

**11. ON DELETE choices?** `RESTRICT` for shelters with survivors (safe delete), `CASCADE` for dependent rows (inventory, medical, memberships), `SET NULL` for team leader.

**12. Why is the ledger immutable?** Audit integrity: corrections are new transactions, so history can always be reconstructed (Q24 proves ledger = inventory).

**13. How do you prevent SQL injection?** All values use `%s` placeholders; dynamic identifiers come only from server-side dictionaries, never from user input.

**14. How are passwords protected?** Salted hashes via Werkzeug (`generate_password_hash`); plain text is never stored or logged.

**15. What is CSRF and how is it handled?** A malicious site making a logged-in browser send requests. Every POST/PUT/DELETE must carry the per-session token in `X-CSRF-Token`.

**16. Why a connection pool?** Reuses connections instead of opening one per request (faster, bounded load).

**17. How would you scale this?** Read replicas for reports, partition the ledger by date, caching dashboard queries, move to Gunicorn + Nginx, add role-based access.

**18. WHERE vs HAVING?** WHERE filters rows before grouping, HAVING filters groups after aggregation (Q5, Q23).

**19. What does the medical trigger do?** After each medical record it recalculates the survivor's `health_status` (Critical / Infected / Injured / Healthy) so dashboards stay consistent.

**20. Possible improvements?** Role-based permissions, audit log table, map view of shelters, WebSocket live alerts, unit tests with a test database.
