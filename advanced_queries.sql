-- =====================================================================
--  ZASMS  |  advanced_queries.sql
--  26 real survival-management queries. Run them one at a time in
--  MySQL Workbench / CLI:   mysql -u root -p zombie_survival_db
-- =====================================================================
USE zombie_survival_db;

-- ---------------------------------------------------------------------
-- Q1. All survivors living in a particular shelter (INNER JOIN)
-- ---------------------------------------------------------------------
SELECT s.survivor_id, s.full_name, s.skill, s.experience_level, s.health_status
FROM Survivors s
INNER JOIN Shelters sh ON sh.shelter_id = s.shelter_id
WHERE sh.shelter_name = 'Fort Haven'
ORDER BY s.full_name;

-- ---------------------------------------------------------------------
-- Q2. Shelters with available capacity (view + filter)
-- ---------------------------------------------------------------------
SELECT shelter_name, capacity, current_population, available_slots, occupancy_pct
FROM vw_shelter_status
WHERE available_slots > 0 AND shelter_status <> 'Abandoned'
ORDER BY available_slots DESC;

-- ---------------------------------------------------------------------
-- Q3. Shelters with critically low water supplies
-- ---------------------------------------------------------------------
SELECT shelter_name, resource_name, available_quantity, minimum_stock_level, stock_pct, severity
FROM vw_low_stock
WHERE resource_category = 'Water'
ORDER BY stock_pct;

-- ---------------------------------------------------------------------
-- Q4. Survivors with medical emergencies (latest record is critical)
-- ---------------------------------------------------------------------
SELECT full_name, shelter_name, injury_type, infection_level, medical_status, recorded_date
FROM vw_critical_medical
WHERE medical_status = 'Critical' OR infection_level IN ('High','Critical')
ORDER BY FIELD(infection_level,'Critical','High','Moderate','Low','None'), recorded_date DESC;

-- ---------------------------------------------------------------------
-- Q5. Teams that completed the most missions (GROUP BY + HAVING)
-- ---------------------------------------------------------------------
SELECT t.team_name, COUNT(*) AS completed_missions
FROM Survival_Teams t
JOIN Mission_Assignments ma ON ma.team_id = t.team_id
WHERE ma.completion_status = 'Completed'
GROUP BY t.team_id, t.team_name
HAVING COUNT(*) >= 1
ORDER BY completed_missions DESC;

-- ---------------------------------------------------------------------
-- Q6. Total food consumption by each shelter
-- ---------------------------------------------------------------------
SELECT sh.shelter_name, r.unit, SUM(t.quantity) AS food_consumed
FROM Resource_Transactions t
JOIN Shelters  sh ON sh.shelter_id = t.shelter_id
JOIN Resources r  ON r.resource_id = t.resource_id
WHERE t.transaction_type = 'Consumption' AND r.resource_category = 'Food'
GROUP BY sh.shelter_id, sh.shelter_name, r.unit
ORDER BY food_consumed DESC;

-- ---------------------------------------------------------------------
-- Q7. Missions that are still in progress (with priority ordering)
-- ---------------------------------------------------------------------
SELECT mission_id, mission_name, mission_location, priority, start_date,
       DATEDIFF(CURDATE(), start_date) AS days_active
FROM Missions
WHERE mission_status = 'In Progress'
ORDER BY FIELD(priority,'Critical','High','Medium','Low');

-- ---------------------------------------------------------------------
-- Q8. Resources that need immediate restocking (critical severity)
-- ---------------------------------------------------------------------
SELECT shelter_name, resource_name, resource_category, available_quantity,
       minimum_stock_level, minimum_stock_level - available_quantity AS shortfall
FROM vw_low_stock
WHERE severity = 'CRITICAL'
ORDER BY shortfall DESC;

-- ---------------------------------------------------------------------
-- Q9. Survivors NOT assigned to any team (LEFT JOIN ... IS NULL)
-- ---------------------------------------------------------------------
SELECT s.survivor_id, s.full_name, s.skill, s.experience_level
FROM Survivors s
LEFT JOIN Team_Members tm ON tm.survivor_id = s.survivor_id
WHERE tm.team_member_id IS NULL
ORDER BY s.full_name;

-- ---------------------------------------------------------------------
-- Q10. Monthly resource consumption (view)
-- ---------------------------------------------------------------------
SELECT period, resource_category, total_consumed
FROM vw_monthly_consumption
ORDER BY period, resource_category;

-- ---------------------------------------------------------------------
-- Q11. Shelters with the highest survivor population (Top 3)
-- ---------------------------------------------------------------------
SELECT shelter_name, current_population, capacity
FROM Shelters
ORDER BY current_population DESC
LIMIT 3;

-- ---------------------------------------------------------------------
-- Q12. Every mission with its assigned team(s) (LEFT JOIN keeps unassigned)
-- ---------------------------------------------------------------------
SELECT m.mission_id, m.mission_name, m.mission_status,
       COALESCE(GROUP_CONCAT(t.team_name ORDER BY t.team_name SEPARATOR ', '), '-- unassigned --') AS assigned_teams
FROM Missions m
LEFT JOIN Mission_Assignments ma ON ma.mission_id = m.mission_id
LEFT JOIN Survival_Teams t       ON t.team_id = ma.team_id
GROUP BY m.mission_id, m.mission_name, m.mission_status
ORDER BY m.mission_id;

-- ---------------------------------------------------------------------
-- Q13. All survivors who have medical records (EXISTS subquery)
-- ---------------------------------------------------------------------
SELECT s.survivor_id, s.full_name, s.health_status,
       (SELECT COUNT(*) FROM Medical_Records m WHERE m.survivor_id = s.survivor_id) AS record_count
FROM Survivors s
WHERE EXISTS (SELECT 1 FROM Medical_Records m WHERE m.survivor_id = s.survivor_id)
ORDER BY record_count DESC, s.full_name;

-- ---------------------------------------------------------------------
-- Q14. Mission success rate (completed / (completed + failed))
-- ---------------------------------------------------------------------
SELECT COUNT(*)                                             AS total_missions,
       SUM(mission_status = 'Completed')                    AS completed,
       SUM(mission_status = 'Failed')                       AS failed,
       SUM(mission_status = 'Aborted')                      AS aborted,
       ROUND(100 * SUM(mission_status = 'Completed') /
             NULLIF(SUM(mission_status IN ('Completed','Failed')), 0), 1) AS success_rate_pct
FROM Missions;

-- ---------------------------------------------------------------------
-- Q15. Teams without an assigned leader
-- ---------------------------------------------------------------------
SELECT team_id, team_name, team_type
FROM Survival_Teams
WHERE leader_id IS NULL;

-- ---------------------------------------------------------------------
-- Q16. Resources transferred between shelters (self-join on the ledger)
-- ---------------------------------------------------------------------
SELECT r.resource_name,
       so.shelter_name AS from_shelter,
       si.shelter_name AS to_shelter,
       tout.quantity,
       tout.transaction_date
FROM Resource_Transactions tout
JOIN Resource_Transactions tin
       ON tin.transaction_type = 'Transfer In'
      AND tin.resource_id = tout.resource_id
      AND tin.quantity = tout.quantity
      AND tin.transaction_date = tout.transaction_date
JOIN Shelters  so ON so.shelter_id = tout.shelter_id
JOIN Shelters  si ON si.shelter_id = tin.shelter_id
JOIN Resources r  ON r.resource_id = tout.resource_id
WHERE tout.transaction_type = 'Transfer Out'
ORDER BY tout.transaction_date DESC;

-- ---------------------------------------------------------------------
-- Q17. Remaining inventory of each resource (RIGHT JOIN keeps resources
--      that no shelter stocks)
-- ---------------------------------------------------------------------
SELECT r.resource_name, r.resource_category, r.unit,
       COALESCE(SUM(i.available_quantity), 0) AS total_remaining
FROM Resource_Inventory i
RIGHT JOIN Resources r ON r.resource_id = i.resource_id
GROUP BY r.resource_id, r.resource_name, r.resource_category, r.unit
ORDER BY r.resource_category, r.resource_name;

-- ---------------------------------------------------------------------
-- Q18. Top five most active teams (missions + members)
-- ---------------------------------------------------------------------
SELECT t.team_name, t.team_type,
       COUNT(DISTINCT ma.assignment_id) AS missions_assigned,
       COUNT(DISTINCT tm.survivor_id)   AS members
FROM Survival_Teams t
LEFT JOIN Mission_Assignments ma ON ma.team_id = t.team_id
LEFT JOIN Team_Members tm        ON tm.team_id = t.team_id
GROUP BY t.team_id, t.team_name, t.team_type
ORDER BY missions_assigned DESC, members DESC
LIMIT 5;

-- ---------------------------------------------------------------------
-- Q19. Overcrowded shelters (>= 90% occupancy)
-- ---------------------------------------------------------------------
SELECT shelter_name, capacity, current_population, occupancy_pct, occupancy_flag
FROM vw_shelter_status
WHERE occupancy_flag = 'OVERCROWDED'
ORDER BY occupancy_pct DESC;

-- ---------------------------------------------------------------------
-- Q20. Complete survival status report (stored procedure)
-- ---------------------------------------------------------------------
CALL sp_survival_status_report();

-- ---------------------------------------------------------------------
-- Q21. CTE: survivors per skill and their share of the population
-- ---------------------------------------------------------------------
WITH skill_counts AS (
    SELECT skill, COUNT(*) AS cnt FROM Survivors GROUP BY skill
)
SELECT skill, cnt,
       ROUND(100 * cnt / (SELECT SUM(cnt) FROM skill_counts), 1) AS pct_of_population
FROM skill_counts
ORDER BY cnt DESC;

-- ---------------------------------------------------------------------
-- Q22. CTE + window function: running net inventory movement per shelter
-- ---------------------------------------------------------------------
WITH movements AS (
    SELECT shelter_id, resource_id, transaction_date,
           IF(transaction_type IN ('Collection','Transfer In'), quantity, -quantity) AS delta
    FROM Resource_Transactions
)
SELECT sh.shelter_name, r.resource_name, m.transaction_date, m.delta,
       SUM(m.delta) OVER (PARTITION BY m.shelter_id, m.resource_id ORDER BY m.transaction_date) AS running_stock
FROM movements m
JOIN Shelters sh ON sh.shelter_id = m.shelter_id
JOIN Resources r ON r.resource_id = m.resource_id
WHERE r.resource_name = 'Drinking Water' AND sh.shelter_name = 'Fort Haven'
ORDER BY m.transaction_date;

-- ---------------------------------------------------------------------
-- Q23. Subquery: shelters holding MORE total stock units than the average
-- ---------------------------------------------------------------------
SELECT sh.shelter_name, SUM(i.available_quantity) AS total_units
FROM Resource_Inventory i
JOIN Shelters sh ON sh.shelter_id = i.shelter_id
GROUP BY sh.shelter_id, sh.shelter_name
HAVING SUM(i.available_quantity) > (
    SELECT AVG(shelter_total) FROM (
        SELECT SUM(available_quantity) AS shelter_total FROM Resource_Inventory GROUP BY shelter_id
    ) AS totals
)
ORDER BY total_units DESC;

-- ---------------------------------------------------------------------
-- Q24. Verify ledger vs. inventory consistency (should return 0 rows)
-- ---------------------------------------------------------------------
SELECT i.shelter_id, i.resource_id, i.available_quantity AS inventory_qty,
       SUM(IF(t.transaction_type IN ('Collection','Transfer In'), t.quantity, -t.quantity)) AS ledger_qty
FROM Resource_Inventory i
JOIN Resource_Transactions t ON t.shelter_id = i.shelter_id AND t.resource_id = i.resource_id
GROUP BY i.inventory_id, i.shelter_id, i.resource_id, i.available_quantity
HAVING inventory_qty <> ledger_qty;

-- ---------------------------------------------------------------------
-- Q25. Survivors by shelter and health status (pivot with conditional SUM)
-- ---------------------------------------------------------------------
SELECT sh.shelter_name,
       COUNT(s.survivor_id)                 AS total,
       SUM(s.health_status = 'Healthy')     AS healthy,
       SUM(s.health_status = 'Injured')     AS injured,
       SUM(s.health_status = 'Infected')    AS infected,
       SUM(s.health_status = 'Critical')    AS critical
FROM Shelters sh
LEFT JOIN Survivors s ON s.shelter_id = sh.shelter_id
GROUP BY sh.shelter_id, sh.shelter_name
ORDER BY total DESC;

-- ---------------------------------------------------------------------
-- Q26. Transaction demo: safe transfer + deliberate failure (rollback)
--      (Run the whole block at once in the mysql client.)
-- ---------------------------------------------------------------------
-- Succeeds: moves 10 tins of food from Fort Haven (1) to Bunker 13 (8)
CALL sp_transfer_resource(1, 8, 1, 10, 'Demo transfer');

-- Fails with 'Insufficient stock' and rolls back BOTH ledger rows:
-- CALL sp_transfer_resource(8, 1, 1, 999999, 'Impossible transfer');

-- Trigger demo: negative stock is impossible
-- INSERT INTO Resource_Transactions (shelter_id, resource_id, transaction_type, quantity, description)
-- VALUES (8, 3, 'Consumption', 999999, 'Should be rejected by trigger');
