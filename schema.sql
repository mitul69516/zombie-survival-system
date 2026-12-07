-- =====================================================================
--  ZOMBIE APOCALYPSE SURVIVAL MANAGEMENT SYSTEM (ZASMS)
--  schema.sql  |  MySQL 8.0+
--  Run with:  mysql -u root -p < database/schema.sql
-- =====================================================================

DROP DATABASE IF EXISTS zombie_survival_db;
CREATE DATABASE zombie_survival_db CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE zombie_survival_db;

-- ---------------------------------------------------------------------
-- 1. SHELTERS
-- current_population is maintained automatically by triggers on Survivors
-- ---------------------------------------------------------------------
CREATE TABLE Shelters (
    shelter_id         INT AUTO_INCREMENT PRIMARY KEY,
    shelter_name       VARCHAR(100) NOT NULL UNIQUE,
    location           VARCHAR(150) NOT NULL,
    capacity           INT NOT NULL,
    current_population INT NOT NULL DEFAULT 0,
    security_level     ENUM('Low','Medium','High','Maximum') NOT NULL DEFAULT 'Medium',
    shelter_status     ENUM('Active','Full','Compromised','Abandoned') NOT NULL DEFAULT 'Active',
    CONSTRAINT chk_shelter_capacity   CHECK (capacity > 0),
    CONSTRAINT chk_shelter_population CHECK (current_population >= 0)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 2. SURVIVORS
-- ---------------------------------------------------------------------
CREATE TABLE Survivors (
    survivor_id      INT AUTO_INCREMENT PRIMARY KEY,
    full_name        VARCHAR(100) NOT NULL,
    age              INT NOT NULL,
    gender           ENUM('Male','Female','Other') NOT NULL,
    contact_number   VARCHAR(30) NULL,
    skill            VARCHAR(50) NOT NULL,
    experience_level ENUM('Novice','Intermediate','Expert','Veteran') NOT NULL DEFAULT 'Novice',
    shelter_id       INT NULL,
    health_status    ENUM('Healthy','Injured','Infected','Critical','Recovering') NOT NULL DEFAULT 'Healthy',
    joining_date     DATE NOT NULL,
    CONSTRAINT chk_survivor_age CHECK (age BETWEEN 0 AND 120),
    CONSTRAINT fk_survivor_shelter FOREIGN KEY (shelter_id)
        REFERENCES Shelters(shelter_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

CREATE INDEX idx_survivor_shelter ON Survivors(shelter_id);
CREATE INDEX idx_survivor_health  ON Survivors(health_status);
CREATE INDEX idx_survivor_skill   ON Survivors(skill);
CREATE INDEX idx_survivor_name    ON Survivors(full_name);

-- ---------------------------------------------------------------------
-- 3. RESOURCES (catalogue)
-- ---------------------------------------------------------------------
CREATE TABLE Resources (
    resource_id         INT AUTO_INCREMENT PRIMARY KEY,
    resource_name       VARCHAR(100) NOT NULL UNIQUE,
    resource_category   ENUM('Food','Water','Medicine','Weapons','Fuel','Equipment') NOT NULL,
    unit                VARCHAR(20) NOT NULL,
    minimum_stock_level INT NOT NULL DEFAULT 10,
    CONSTRAINT chk_resource_min CHECK (minimum_stock_level >= 0)
) ENGINE=InnoDB;

CREATE INDEX idx_resource_category ON Resources(resource_category);

-- ---------------------------------------------------------------------
-- 4. RESOURCE_INVENTORY (stock per shelter per resource)
-- Only ever modified by triggers on Resource_Transactions.
-- ---------------------------------------------------------------------
CREATE TABLE Resource_Inventory (
    inventory_id       INT AUTO_INCREMENT PRIMARY KEY,
    shelter_id         INT NOT NULL,
    resource_id        INT NOT NULL,
    available_quantity INT NOT NULL DEFAULT 0,
    last_updated       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT chk_inventory_qty CHECK (available_quantity >= 0),
    CONSTRAINT uq_inventory UNIQUE (shelter_id, resource_id),
    CONSTRAINT fk_inv_shelter  FOREIGN KEY (shelter_id)  REFERENCES Shelters(shelter_id)   ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_inv_resource FOREIGN KEY (resource_id) REFERENCES Resources(resource_id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

CREATE INDEX idx_inventory_resource ON Resource_Inventory(resource_id);

-- ---------------------------------------------------------------------
-- 5. SURVIVAL_TEAMS
-- ---------------------------------------------------------------------
CREATE TABLE Survival_Teams (
    team_id     INT AUTO_INCREMENT PRIMARY KEY,
    team_name   VARCHAR(100) NOT NULL UNIQUE,
    team_type   ENUM('Scavenger','Medical','Combat','Recon','Engineering','Rescue') NOT NULL,
    leader_id   INT NULL,
    shelter_id  INT NOT NULL,
    CONSTRAINT fk_team_leader  FOREIGN KEY (leader_id)  REFERENCES Survivors(survivor_id) ON DELETE SET NULL ON UPDATE CASCADE,
    CONSTRAINT fk_team_shelter FOREIGN KEY (shelter_id) REFERENCES Shelters(shelter_id)   ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

CREATE INDEX idx_team_shelter ON Survival_Teams(shelter_id);
CREATE INDEX idx_team_leader  ON Survival_Teams(leader_id);

-- ---------------------------------------------------------------------
-- 6. TEAM_MEMBERS
-- UNIQUE(survivor_id) => a survivor can belong to only ONE team
-- ---------------------------------------------------------------------
CREATE TABLE Team_Members (
    team_member_id INT AUTO_INCREMENT PRIMARY KEY,
    team_id        INT NOT NULL,
    survivor_id    INT NOT NULL,
    assigned_date  DATE NOT NULL,
    member_role    ENUM('Leader','Medic','Scout','Fighter','Engineer','Support') NOT NULL DEFAULT 'Support',
    CONSTRAINT uq_one_team_per_survivor UNIQUE (survivor_id),
    CONSTRAINT fk_tm_team     FOREIGN KEY (team_id)     REFERENCES Survival_Teams(team_id) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_tm_survivor FOREIGN KEY (survivor_id) REFERENCES Survivors(survivor_id)  ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

CREATE INDEX idx_tm_team ON Team_Members(team_id);

-- ---------------------------------------------------------------------
-- 7. MISSIONS
-- ---------------------------------------------------------------------
CREATE TABLE Missions (
    mission_id       INT AUTO_INCREMENT PRIMARY KEY,
    mission_name     VARCHAR(150) NOT NULL,
    mission_type     ENUM('Supply Run','Rescue','Reconnaissance','Medical Supply','Fortification','Extermination','Evacuation') NOT NULL,
    mission_location VARCHAR(150) NOT NULL,
    priority         ENUM('Low','Medium','High','Critical') NOT NULL DEFAULT 'Medium',
    start_date       DATE NOT NULL,
    end_date         DATE NULL,
    mission_status   ENUM('Planned','In Progress','Completed','Failed','Aborted') NOT NULL DEFAULT 'Planned',
    outcome          TEXT NULL,
    CONSTRAINT chk_mission_dates CHECK (end_date IS NULL OR end_date >= start_date)
) ENGINE=InnoDB;

CREATE INDEX idx_mission_status   ON Missions(mission_status);
CREATE INDEX idx_mission_priority ON Missions(priority);

-- ---------------------------------------------------------------------
-- 8. MISSION_ASSIGNMENTS
-- ---------------------------------------------------------------------
CREATE TABLE Mission_Assignments (
    assignment_id     INT AUTO_INCREMENT PRIMARY KEY,
    mission_id        INT NOT NULL,
    team_id           INT NOT NULL,
    assigned_date     DATE NOT NULL,
    completion_status ENUM('Assigned','In Progress','Completed','Failed') NOT NULL DEFAULT 'Assigned',
    CONSTRAINT uq_mission_team UNIQUE (mission_id, team_id),
    CONSTRAINT fk_ma_mission FOREIGN KEY (mission_id) REFERENCES Missions(mission_id)       ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_ma_team    FOREIGN KEY (team_id)    REFERENCES Survival_Teams(team_id)    ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

CREATE INDEX idx_ma_team ON Mission_Assignments(team_id);

-- ---------------------------------------------------------------------
-- 9. MEDICAL_RECORDS
-- ---------------------------------------------------------------------
CREATE TABLE Medical_Records (
    medical_id      INT AUTO_INCREMENT PRIMARY KEY,
    survivor_id     INT NOT NULL,
    injury_type     VARCHAR(120) NOT NULL,
    infection_level ENUM('None','Low','Moderate','High','Critical') NOT NULL DEFAULT 'None',
    treatment       TEXT NULL,
    medical_status  ENUM('Under Treatment','Stable','Critical','Recovered','Quarantined') NOT NULL DEFAULT 'Under Treatment',
    recorded_date   DATE NOT NULL,
    CONSTRAINT fk_med_survivor FOREIGN KEY (survivor_id) REFERENCES Survivors(survivor_id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

CREATE INDEX idx_med_survivor ON Medical_Records(survivor_id);
CREATE INDEX idx_med_status   ON Medical_Records(medical_status);

-- ---------------------------------------------------------------------
-- 10. RESOURCE_TRANSACTIONS (immutable ledger)
-- ---------------------------------------------------------------------
CREATE TABLE Resource_Transactions (
    transaction_id   INT AUTO_INCREMENT PRIMARY KEY,
    shelter_id       INT NOT NULL,
    resource_id      INT NOT NULL,
    transaction_type ENUM('Collection','Consumption','Transfer In','Transfer Out') NOT NULL,
    quantity         INT NOT NULL,
    transaction_date DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    description      VARCHAR(255) NULL,
    CONSTRAINT chk_tx_qty CHECK (quantity > 0),
    CONSTRAINT fk_tx_shelter  FOREIGN KEY (shelter_id)  REFERENCES Shelters(shelter_id)   ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_tx_resource FOREIGN KEY (resource_id) REFERENCES Resources(resource_id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

CREATE INDEX idx_tx_date          ON Resource_Transactions(transaction_date);
CREATE INDEX idx_tx_shelter_res   ON Resource_Transactions(shelter_id, resource_id);
CREATE INDEX idx_tx_type          ON Resource_Transactions(transaction_type);

-- ---------------------------------------------------------------------
-- AUXILIARY: command_users (login accounts, bcrypt/scrypt hashed passwords)
-- ---------------------------------------------------------------------
CREATE TABLE command_users (
    user_id       INT AUTO_INCREMENT PRIMARY KEY,
    username      VARCHAR(50)  NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    full_name     VARCHAR(100) NOT NULL,
    role          VARCHAR(30)  NOT NULL DEFAULT 'Commander',
    created_at    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;


-- =====================================================================
--  FUNCTIONS
-- =====================================================================
DELIMITER $$

CREATE FUNCTION fn_stock_status(p_qty INT, p_min INT) RETURNS VARCHAR(10)
DETERMINISTIC
BEGIN
    RETURN CASE
        WHEN p_qty < p_min * 0.5 THEN 'CRITICAL'
        WHEN p_qty < p_min       THEN 'LOW'
        ELSE 'OK'
    END;
END$$

-- =====================================================================
--  TRIGGERS
-- =====================================================================

-- ---- Shelter population / capacity management ------------------------
CREATE TRIGGER trg_shelter_before_update
BEFORE UPDATE ON Shelters FOR EACH ROW
BEGIN
    IF NEW.capacity < NEW.current_population THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Capacity cannot be lower than the current population.';
    END IF;
END$$

CREATE TRIGGER trg_survivor_before_insert
BEFORE INSERT ON Survivors FOR EACH ROW
BEGIN
    DECLARE v_cap INT;
    DECLARE v_pop INT;
    DECLARE v_status VARCHAR(20);
    IF NEW.shelter_id IS NOT NULL THEN
        SELECT capacity, current_population, shelter_status INTO v_cap, v_pop, v_status
          FROM Shelters WHERE shelter_id = NEW.shelter_id;
        IF v_pop >= v_cap THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Shelter is at full capacity - cannot admit more survivors.';
        END IF;
        IF v_status = 'Abandoned' THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Shelter is abandoned - cannot admit survivors.';
        END IF;
    END IF;
END$$

CREATE TRIGGER trg_survivor_before_update
BEFORE UPDATE ON Survivors FOR EACH ROW
BEGIN
    DECLARE v_cap INT;
    DECLARE v_pop INT;
    DECLARE v_status VARCHAR(20);
    IF NEW.shelter_id IS NOT NULL AND NOT (NEW.shelter_id <=> OLD.shelter_id) THEN
        SELECT capacity, current_population, shelter_status INTO v_cap, v_pop, v_status
          FROM Shelters WHERE shelter_id = NEW.shelter_id;
        IF v_pop >= v_cap THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Target shelter is at full capacity.';
        END IF;
        IF v_status = 'Abandoned' THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Target shelter is abandoned.';
        END IF;
    END IF;
END$$

CREATE TRIGGER trg_survivor_after_insert
AFTER INSERT ON Survivors FOR EACH ROW
BEGIN
    IF NEW.shelter_id IS NOT NULL THEN
        UPDATE Shelters SET current_population = current_population + 1 WHERE shelter_id = NEW.shelter_id;
    END IF;
END$$

CREATE TRIGGER trg_survivor_after_update
AFTER UPDATE ON Survivors FOR EACH ROW
BEGIN
    IF NOT (NEW.shelter_id <=> OLD.shelter_id) THEN
        IF OLD.shelter_id IS NOT NULL THEN
            UPDATE Shelters SET current_population = current_population - 1 WHERE shelter_id = OLD.shelter_id;
        END IF;
        IF NEW.shelter_id IS NOT NULL THEN
            UPDATE Shelters SET current_population = current_population + 1 WHERE shelter_id = NEW.shelter_id;
        END IF;
    END IF;
END$$

CREATE TRIGGER trg_survivor_after_delete
AFTER DELETE ON Survivors FOR EACH ROW
BEGIN
    IF OLD.shelter_id IS NOT NULL THEN
        UPDATE Shelters SET current_population = current_population - 1 WHERE shelter_id = OLD.shelter_id;
    END IF;
END$$

-- ---- Medical record keeps survivor health_status in sync -------------
CREATE TRIGGER trg_medical_after_insert
AFTER INSERT ON Medical_Records FOR EACH ROW
BEGIN
    UPDATE Survivors SET health_status = CASE
        WHEN NEW.medical_status = 'Critical'  THEN 'Critical'
        WHEN NEW.medical_status = 'Recovered' THEN 'Healthy'
        WHEN NEW.medical_status = 'Quarantined' OR NEW.infection_level IN ('Moderate','High','Critical') THEN 'Infected'
        ELSE 'Injured' END
    WHERE survivor_id = NEW.survivor_id;
END$$

CREATE TRIGGER trg_medical_after_update
AFTER UPDATE ON Medical_Records FOR EACH ROW
BEGIN
    -- only the most recent record decides the survivor's current health status
    IF NEW.medical_id = (SELECT MAX(m.medical_id) FROM Medical_Records m WHERE m.survivor_id = NEW.survivor_id) THEN
        UPDATE Survivors SET health_status = CASE
            WHEN NEW.medical_status = 'Critical'  THEN 'Critical'
            WHEN NEW.medical_status = 'Recovered' THEN 'Healthy'
            WHEN NEW.medical_status = 'Quarantined' OR NEW.infection_level IN ('Moderate','High','Critical') THEN 'Infected'
            ELSE 'Injured' END
        WHERE survivor_id = NEW.survivor_id;
    END IF;
END$$

-- ---- LIVE INVENTORY ENGINE ------------------------------------------
-- 1) BEFORE INSERT: refuse any outgoing movement that would make stock negative
CREATE TRIGGER trg_tx_before_insert
BEFORE INSERT ON Resource_Transactions FOR EACH ROW
BEGIN
    DECLARE v_stock INT DEFAULT 0;
    IF NEW.transaction_type IN ('Consumption','Transfer Out') THEN
        SELECT COALESCE(SUM(available_quantity), 0) INTO v_stock
          FROM Resource_Inventory
         WHERE shelter_id = NEW.shelter_id AND resource_id = NEW.resource_id;
        IF v_stock < NEW.quantity THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Insufficient stock: this transaction would create negative inventory.';
        END IF;
    END IF;
END$$

-- 2) AFTER INSERT: apply the movement to the inventory (upsert)
CREATE TRIGGER trg_tx_after_insert
AFTER INSERT ON Resource_Transactions FOR EACH ROW
BEGIN
    DECLARE v_delta INT;
    SET v_delta = IF(NEW.transaction_type IN ('Collection','Transfer In'), NEW.quantity, -NEW.quantity);
    INSERT INTO Resource_Inventory (shelter_id, resource_id, available_quantity)
    VALUES (NEW.shelter_id, NEW.resource_id, GREATEST(v_delta, 0))
    ON DUPLICATE KEY UPDATE available_quantity = available_quantity + v_delta;
END$$

-- 3) The ledger is append-only (audit integrity)
CREATE TRIGGER trg_tx_before_update
BEFORE UPDATE ON Resource_Transactions FOR EACH ROW
BEGIN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Transactions are immutable. Record a correcting transaction instead.';
END$$

CREATE TRIGGER trg_tx_before_delete
BEFORE DELETE ON Resource_Transactions FOR EACH ROW
BEGIN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Transactions are immutable and cannot be deleted.';
END$$

-- =====================================================================
--  STORED PROCEDURES
-- =====================================================================

-- Atomic transfer between two shelters (two ledger rows inside ONE transaction)
CREATE PROCEDURE sp_transfer_resource(
    IN p_from INT, IN p_to INT, IN p_resource INT, IN p_qty INT, IN p_note VARCHAR(150))
BEGIN
    DECLARE v_from_name VARCHAR(100);
    DECLARE v_to_name   VARCHAR(100);
    DECLARE v_now       DATETIME DEFAULT NOW();
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    IF p_qty IS NULL OR p_qty <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Transfer quantity must be greater than zero.';
    END IF;
    IF p_from = p_to THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Source and destination shelters must be different.';
    END IF;

    SELECT shelter_name INTO v_from_name FROM Shelters WHERE shelter_id = p_from;
    SELECT shelter_name INTO v_to_name   FROM Shelters WHERE shelter_id = p_to;
    IF v_from_name IS NULL OR v_to_name IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Source or destination shelter does not exist.';
    END IF;

    START TRANSACTION;
        INSERT INTO Resource_Transactions (shelter_id, resource_id, transaction_type, quantity, transaction_date, description)
        VALUES (p_from, p_resource, 'Transfer Out', p_qty, v_now,
                CONCAT('Transfer to ', v_to_name, IF(p_note IS NULL OR p_note = '', '', CONCAT(' - ', p_note))));
        INSERT INTO Resource_Transactions (shelter_id, resource_id, transaction_type, quantity, transaction_date, description)
        VALUES (p_to, p_resource, 'Transfer In', p_qty, v_now,
                CONCAT('Transfer from ', v_from_name, IF(p_note IS NULL OR p_note = '', '', CONCAT(' - ', p_note))));
    COMMIT;
END$$

-- Close a mission and settle all its team assignments atomically
CREATE PROCEDURE sp_close_mission(IN p_mission INT, IN p_status VARCHAR(20), IN p_outcome TEXT)
BEGIN
    DECLARE v_exists INT DEFAULT 0;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    IF p_status NOT IN ('Completed','Failed','Aborted') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Status must be Completed, Failed or Aborted.';
    END IF;
    SELECT COUNT(*) INTO v_exists FROM Missions WHERE mission_id = p_mission;
    IF v_exists = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Mission not found.';
    END IF;

    START TRANSACTION;
        UPDATE Missions
           SET mission_status = p_status,
               end_date = COALESCE(end_date, GREATEST(start_date, CURDATE())),
               outcome  = p_outcome
         WHERE mission_id = p_mission;
        UPDATE Mission_Assignments
           SET completion_status = IF(p_status = 'Completed', 'Completed', 'Failed')
         WHERE mission_id = p_mission AND completion_status IN ('Assigned','In Progress');
    COMMIT;
END$$

-- One-call survival status report
CREATE PROCEDURE sp_survival_status_report()
BEGIN
    SELECT 'Total survivors' AS metric, COUNT(*) AS value FROM Survivors
    UNION ALL SELECT 'Infected / critical survivors', COUNT(*) FROM Survivors WHERE health_status IN ('Infected','Critical')
    UNION ALL SELECT 'Active shelters', COUNT(*) FROM Shelters WHERE shelter_status IN ('Active','Full')
    UNION ALL SELECT 'Overcrowded shelters (>=90%)', COUNT(*) FROM Shelters WHERE current_population * 100 / capacity >= 90
    UNION ALL SELECT 'Survival teams', COUNT(*) FROM Survival_Teams
    UNION ALL SELECT 'Missions in progress', COUNT(*) FROM Missions WHERE mission_status = 'In Progress'
    UNION ALL SELECT 'Missions completed', COUNT(*) FROM Missions WHERE mission_status = 'Completed'
    UNION ALL SELECT 'Low-stock alerts', COUNT(*) FROM Resource_Inventory i JOIN Resources r ON r.resource_id = i.resource_id WHERE i.available_quantity < r.minimum_stock_level
    UNION ALL SELECT 'Critical stock alerts', COUNT(*) FROM Resource_Inventory i JOIN Resources r ON r.resource_id = i.resource_id WHERE i.available_quantity < r.minimum_stock_level * 0.5;
END$$

DELIMITER ;

-- =====================================================================
--  VIEWS
-- =====================================================================
CREATE VIEW vw_shelter_status AS
SELECT sh.shelter_id, sh.shelter_name, sh.location, sh.capacity, sh.current_population,
       sh.capacity - sh.current_population                       AS available_slots,
       ROUND(sh.current_population * 100 / sh.capacity, 1)       AS occupancy_pct,
       CASE WHEN sh.current_population * 100 / sh.capacity >= 90 THEN 'OVERCROWDED'
            WHEN sh.current_population * 100 / sh.capacity >= 70 THEN 'NEAR CAPACITY'
            ELSE 'AVAILABLE' END                                 AS occupancy_flag,
       sh.security_level, sh.shelter_status
FROM Shelters sh;

CREATE VIEW vw_low_stock AS
SELECT sh.shelter_id, sh.shelter_name, r.resource_id, r.resource_name, r.resource_category, r.unit,
       i.available_quantity, r.minimum_stock_level,
       ROUND(i.available_quantity * 100 / NULLIF(r.minimum_stock_level, 0), 1) AS stock_pct,
       fn_stock_status(i.available_quantity, r.minimum_stock_level)           AS severity
FROM Resource_Inventory i
JOIN Shelters  sh ON sh.shelter_id  = i.shelter_id
JOIN Resources r  ON r.resource_id  = i.resource_id
WHERE i.available_quantity < r.minimum_stock_level;

CREATE VIEW vw_team_performance AS
SELECT t.team_id, t.team_name, t.team_type,
       COUNT(ma.assignment_id)                                              AS missions_assigned,
       COALESCE(SUM(ma.completion_status = 'Completed'), 0)                 AS missions_completed,
       COALESCE(SUM(ma.completion_status = 'Failed'), 0)                    AS missions_failed,
       COALESCE(SUM(ma.completion_status IN ('Assigned','In Progress')), 0) AS missions_pending,
       ROUND(100 * SUM(ma.completion_status = 'Completed') /
             NULLIF(SUM(ma.completion_status IN ('Completed','Failed')), 0), 1) AS success_rate_pct
FROM Survival_Teams t
LEFT JOIN Mission_Assignments ma ON ma.team_id = t.team_id
GROUP BY t.team_id, t.team_name, t.team_type;

CREATE VIEW vw_monthly_consumption AS
SELECT DATE_FORMAT(t.transaction_date, '%Y-%m') AS period,
       r.resource_category, SUM(t.quantity) AS total_consumed
FROM Resource_Transactions t
JOIN Resources r ON r.resource_id = t.resource_id
WHERE t.transaction_type = 'Consumption'
GROUP BY DATE_FORMAT(t.transaction_date, '%Y-%m'), r.resource_category;

CREATE VIEW vw_critical_medical AS
WITH latest AS (
    SELECT survivor_id, MAX(medical_id) AS mid FROM Medical_Records GROUP BY survivor_id
)
SELECT md.medical_id, sv.survivor_id, sv.full_name, sh.shelter_name,
       md.injury_type, md.infection_level, md.medical_status, md.treatment, md.recorded_date
FROM latest l
JOIN Medical_Records md ON md.medical_id = l.mid
JOIN Survivors sv       ON sv.survivor_id = md.survivor_id
LEFT JOIN Shelters sh   ON sh.shelter_id  = sv.shelter_id
WHERE md.medical_status IN ('Critical','Quarantined') OR md.infection_level IN ('High','Critical');
