-- =====================================================================
--  ZASMS  |  sample_data.sql
--  Run AFTER schema.sql:   mysql -u root -p < database/sample_data.sql
--  Notes:
--   * Shelter populations are filled by triggers (do NOT insert them).
--   * Inventory is filled by triggers from Resource_Transactions.
--   * Survivor health_status is kept in sync by the medical-record trigger.
--   * Dates are relative to NOW() so charts always look "live".
-- =====================================================================
USE zombie_survival_db;

-- ---------------------------------------------------------------- SHELTERS (8)
INSERT INTO Shelters (shelter_name, location, capacity, security_level, shelter_status) VALUES
('Fort Haven',        'Northern Ridge Military Depot',        8,  'Maximum', 'Active'),
('Camp Hope',         'Riverside Secondary School Complex',   6,  'Medium',  'Full'),
('St. Marguerite Sanctuary', 'Old Cathedral & Hospital Wing', 5,  'High',    'Active'),
('Ironworks Bastion', 'Decommissioned Steel Factory, Sector 4', 7, 'High',   'Active'),
('Lighthouse Point',  'Coastal Lighthouse & Harbour Office',  4,  'Medium',  'Full'),
('Greenfield Commune','Agricultural University Farmlands',    10, 'Low',     'Active'),
('Summit Watch',      'Hilltop Radio Tower Station',          5,  'High',    'Active'),
('Bunker 13',         'Underground Metro Maintenance Tunnel', 6,  'Maximum', 'Compromised');

-- -------------------------------------------------------------- RESOURCES (14)
INSERT INTO Resources (resource_name, resource_category, unit, minimum_stock_level) VALUES
('Canned Food Rations',          'Food',      'tins',    200),
('Rice & Grain Sacks',           'Food',      'kg',      150),
('Drinking Water',               'Water',     'litres',  500),
('Water Purification Tablets',   'Water',     'boxes',    40),
('Antibiotics',                  'Medicine',  'packs',    60),
('Anti-T Serum (Antiviral)',     'Medicine',  'vials',    30),
('First Aid Kits',               'Medicine',  'kits',     40),
('Diesel Fuel',                  'Fuel',      'litres',  300),
('Generator Batteries',          'Equipment', 'units',    25),
('Hunting Rifles',               'Weapons',   'units',    20),
('Rifle Ammunition 7.62mm',      'Weapons',   'boxes',    80),
('Machetes',                     'Weapons',   'units',    30),
('Barricade Materials',          'Equipment', 'kits',     50),
('Two-Way Radio Sets',           'Equipment', 'units',    15);

-- -------------------------------------------------------------- SURVIVORS (32)
-- (health_status shown here is what the medical trigger will confirm)
INSERT INTO Survivors (full_name, age, gender, contact_number, skill, experience_level, shelter_id, health_status, joining_date) VALUES
-- Fort Haven (1)
('Arjun Rathore',    34, 'Male',   'RAD-1001', 'Fighter',        'Veteran',      1, 'Healthy',  CURDATE() - INTERVAL 210 DAY),
('Maya Fernandes',   29, 'Female', 'RAD-1002', 'Medic',          'Expert',       1, 'Injured',  CURDATE() - INTERVAL 205 DAY),
('Viktor Petrov',    41, 'Male',   'RAD-1003', 'Engineer',       'Expert',       1, 'Healthy',  CURDATE() - INTERVAL 200 DAY),
('Aisha Khan',       27, 'Female', 'RAD-1004', 'Scout',          'Intermediate', 1, 'Injured',  CURDATE() - INTERVAL 180 DAY),
('Daniel Okafor',    38, 'Male',   'RAD-1005', 'Scavenger',      'Expert',       1, 'Healthy',  CURDATE() - INTERVAL 175 DAY),
('Sara Lindqvist',   31, 'Female', 'RAD-1006', 'Radio Operator', 'Intermediate', 1, 'Healthy',  CURDATE() - INTERVAL 150 DAY),
('Rohan Mehta',      24, 'Male',   'RAD-1007', 'Mechanic',       'Novice',       1, 'Critical', CURDATE() - INTERVAL 120 DAY),
-- Camp Hope (2)
('Elena Rodriguez',  36, 'Female', 'RAD-2001', 'Fighter',        'Veteran',      2, 'Healthy',  CURDATE() - INTERVAL 190 DAY),
('Kabir Singh',      33, 'Male',   'RAD-2002', 'Hunter',         'Expert',       2, 'Infected', CURDATE() - INTERVAL 185 DAY),
('Hana Watanabe',    26, 'Female', 'RAD-2003', 'Scout',          'Intermediate', 2, 'Critical', CURDATE() - INTERVAL 160 DAY),
('Marcus Johnson',   45, 'Male',   'RAD-2004', 'Fighter',        'Veteran',      2, 'Healthy',  CURDATE() - INTERVAL 155 DAY),
('Priya Nair',       30, 'Female', 'RAD-2005', 'Medic',          'Intermediate', 2, 'Healthy',  CURDATE() - INTERVAL 140 DAY),
('Tomas Novak',      22, 'Male',   'RAD-2006', 'Scavenger',      'Novice',       2, 'Healthy',  CURDATE() - INTERVAL 90 DAY),
-- St. Marguerite Sanctuary (3)
('Dr. Leila Haddad', 43, 'Female', 'RAD-3001', 'Medic',          'Veteran',      3, 'Healthy',  CURDATE() - INTERVAL 220 DAY),
('Nikhil Bhatt',     28, 'Male',   'RAD-3002', 'Medic',          'Intermediate', 3, 'Healthy',  CURDATE() - INTERVAL 170 DAY),
('Grace Mwangi',     35, 'Female', 'RAD-3003', 'Cook',           'Intermediate', 3, 'Healthy',  CURDATE() - INTERVAL 130 DAY),
('Oliver Grant',     52, 'Male',   'RAD-3004', 'Farmer',         'Expert',       3, 'Healthy',  CURDATE() - INTERVAL 100 DAY),
-- Ironworks Bastion (4)
('Ivan Volkov',      39, 'Male',   'RAD-4001', 'Engineer',       'Veteran',      4, 'Injured',  CURDATE() - INTERVAL 195 DAY),
('Zoya Sharma',      25, 'Female', 'RAD-4002', 'Mechanic',       'Intermediate', 4, 'Healthy',  CURDATE() - INTERVAL 165 DAY),
('Carlos Mendes',    32, 'Male',   'RAD-4003', 'Engineer',       'Intermediate', 4, 'Injured',  CURDATE() - INTERVAL 110 DAY),
-- Lighthouse Point (5)
('Ananya Iyer',      23, 'Female', 'RAD-5001', 'Scout',          'Novice',       5, 'Infected', CURDATE() - INTERVAL 80 DAY),
('Jack Sullivan',    47, 'Male',   'RAD-5002', 'Fighter',        'Veteran',      5, 'Injured',  CURDATE() - INTERVAL 200 DAY),
('Fatima Al-Sayed',  34, 'Female', 'RAD-5003', 'Radio Operator', 'Expert',       5, 'Healthy',  CURDATE() - INTERVAL 145 DAY),
('Ethan Brooks',     29, 'Male',   'RAD-5004', 'Scavenger',      'Intermediate', 5, 'Infected', CURDATE() - INTERVAL 95 DAY),
-- Greenfield Commune (6)
('Mei Lin Chen',     31, 'Female', 'RAD-6001', 'Scout',          'Expert',       6, 'Healthy',  CURDATE() - INTERVAL 175 DAY),
('Samuel Adeyemi',   40, 'Male',   'RAD-6002', 'Hunter',         'Expert',       6, 'Injured',  CURDATE() - INTERVAL 150 DAY),
('Rhea Kapoor',      26, 'Female', 'RAD-6003', 'Scavenger',      'Novice',       6, 'Healthy',  CURDATE() - INTERVAL 60 DAY),
-- Summit Watch (7)
('Lucas Moreau',     37, 'Male',   'RAD-7001', 'Scout',          'Expert',       7, 'Healthy',  CURDATE() - INTERVAL 135 DAY),
('Tanvi Desai',      28, 'Female', 'RAD-7002', 'Cook',           'Novice',       7, 'Healthy',  CURDATE() - INTERVAL 70 DAY),
('Harpreet Gill',    44, 'Male',   'RAD-7003', 'Farmer',         'Intermediate', 7, 'Injured',  CURDATE() - INTERVAL 125 DAY),
-- Bunker 13 (8)
('Nadia Volkova',    33, 'Female', 'RAD-8001', 'Fighter',        'Expert',       8, 'Injured',  CURDATE() - INTERVAL 115 DAY),
('Leo Fischer',      21, 'Male',   'RAD-8002', 'Scavenger',      'Novice',       8, 'Critical', CURDATE() - INTERVAL 30 DAY);

-- ---------------------------------------------------------- SURVIVAL TEAMS (7)
-- Team 7 intentionally has NO leader (used by the "teams without leader" query)
INSERT INTO Survival_Teams (team_name, team_type, leader_id, shelter_id) VALUES
('Alpha Scavengers',  'Scavenger',   5,    1),
('Bravo Strike Unit', 'Combat',      8,    2),
('Delta Medic Corps', 'Medical',     14,   3),
('Echo Recon Wing',   'Recon',       25,   6),
('Foxtrot Engineers', 'Engineering', 18,   4),
('Gamma Rescue Force','Rescue',      22,   5),
('Omega Shadow Scouts','Recon',      NULL, 7);

-- ---------------------------------------------------------- TEAM MEMBERS (24)
INSERT INTO Team_Members (team_id, survivor_id, assigned_date, member_role) VALUES
(1, 5,  CURDATE() - INTERVAL 170 DAY, 'Leader'),
(1, 1,  CURDATE() - INTERVAL 168 DAY, 'Fighter'),
(1, 4,  CURDATE() - INTERVAL 160 DAY, 'Scout'),
(1, 7,  CURDATE() - INTERVAL 100 DAY, 'Support'),
(2, 8,  CURDATE() - INTERVAL 185 DAY, 'Leader'),
(2, 11, CURDATE() - INTERVAL 150 DAY, 'Fighter'),
(2, 9,  CURDATE() - INTERVAL 140 DAY, 'Fighter'),
(2, 10, CURDATE() - INTERVAL 130 DAY, 'Scout'),
(3, 14, CURDATE() - INTERVAL 215 DAY, 'Leader'),
(3, 15, CURDATE() - INTERVAL 165 DAY, 'Medic'),
(3, 16, CURDATE() - INTERVAL 120 DAY, 'Support'),
(4, 25, CURDATE() - INTERVAL 170 DAY, 'Leader'),
(4, 26, CURDATE() - INTERVAL 145 DAY, 'Fighter'),
(4, 27, CURDATE() - INTERVAL 55 DAY,  'Scout'),
(5, 18, CURDATE() - INTERVAL 190 DAY, 'Leader'),
(5, 19, CURDATE() - INTERVAL 160 DAY, 'Engineer'),
(5, 20, CURDATE() - INTERVAL 105 DAY, 'Engineer'),
(5, 3,  CURDATE() - INTERVAL 150 DAY, 'Engineer'),
(6, 22, CURDATE() - INTERVAL 195 DAY, 'Leader'),
(6, 23, CURDATE() - INTERVAL 140 DAY, 'Support'),
(6, 24, CURDATE() - INTERVAL 90 DAY,  'Scout'),
(6, 21, CURDATE() - INTERVAL 75 DAY,  'Scout'),
(7, 28, CURDATE() - INTERVAL 130 DAY, 'Scout'),
(7, 30, CURDATE() - INTERVAL 120 DAY, 'Support');

-- --------------------------------------------------------------- MISSIONS (16)
INSERT INTO Missions (mission_name, mission_type, mission_location, priority, start_date, end_date, mission_status, outcome) VALUES
('Operation Clear Water',         'Supply Run',     'Lakeside Pumping Station',        'High',     CURDATE() - INTERVAL 60 DAY, CURDATE() - INTERVAL 57 DAY, 'Completed', 'Secured 800 litres of clean water and 2 working pumps.'),
('Pharmacy Sweep Downtown',       'Medical Supply', 'St. Mary Pharmacy District',      'Critical', CURDATE() - INTERVAL 50 DAY, CURDATE() - INTERVAL 47 DAY, 'Completed', 'Recovered antibiotics, first-aid kits and 12 serum vials.'),
('Rescue at Greenfield School',   'Rescue',         'Greenfield Primary School',       'High',     CURDATE() - INTERVAL 45 DAY, CURDATE() - INTERVAL 44 DAY, 'Completed', 'Six civilians rescued; no team casualties.'),
('Highway Recon Alpha',           'Reconnaissance', 'NH-22 Highway Corridor',          'Medium',   CURDATE() - INTERVAL 40 DAY, CURDATE() - INTERVAL 38 DAY, 'Completed', 'Route cleared of major hordes; 3 safe rest points mapped.'),
('Fuel Depot Raid I',             'Supply Run',     'Eastgate Fuel Depot',             'High',     CURDATE() - INTERVAL 35 DAY, CURDATE() - INTERVAL 33 DAY, 'Failed',    'Ambushed by a horde; team retreated with 2 injuries and no fuel.'),
('Wall Reinforcement North',      'Fortification',  'Fort Haven North Perimeter',      'Medium',   CURDATE() - INTERVAL 30 DAY, CURDATE() - INTERVAL 26 DAY, 'Completed', 'Perimeter wall raised by 2 m and razor wire installed.'),
('Horde Cull - Hospital Perimeter','Extermination', 'Central General Hospital',        'Critical', CURDATE() - INTERVAL 28 DAY, CURDATE() - INTERVAL 27 DAY, 'Completed', 'Approx. 140 walkers eliminated; hospital perimeter secured.'),
('Radio Tower Restoration',       'Fortification',  'Hilltop Radio Tower',             'Medium',   CURDATE() - INTERVAL 22 DAY, CURDATE() - INTERVAL 20 DAY, 'Completed', 'Long-range transmitter restored; contact with 2 distant colonies.'),
('Evacuation of Riverside Camp',  'Evacuation',     'Riverside Transit Camp',          'Critical', CURDATE() - INTERVAL 18 DAY, CURDATE() - INTERVAL 16 DAY, 'Completed', '11 survivors evacuated before the camp fell.'),
('Warehouse Food Haul',           'Supply Run',     'Central Cold-Storage Warehouse',  'High',     CURDATE() - INTERVAL 14 DAY, NULL, 'In Progress', NULL),
('Anti-T Serum Courier',          'Medical Supply', 'Bunker 13 -> St. Marguerite',     'Critical', CURDATE() - INTERVAL 6 DAY,  NULL, 'In Progress', NULL),
('Survivor Signal Investigation', 'Reconnaissance', 'Old Quarry Sector',               'Medium',   CURDATE() - INTERVAL 5 DAY,  NULL, 'In Progress', NULL),
('Bridge Clearing Operation',     'Extermination',  'Iron Bridge Crossing',            'High',     CURDATE() - INTERVAL 3 DAY,  NULL, 'In Progress', NULL),
('Seed Vault Expedition',         'Supply Run',     'Agricultural University Vault',   'Medium',   CURDATE() + INTERVAL 3 DAY,  NULL, 'Planned', NULL),
('Mall Evacuation',               'Evacuation',     'Skyline Shopping Mall',           'Critical', CURDATE() + INTERVAL 1 DAY,  NULL, 'Planned', NULL),
('Fuel Depot Raid II',            'Supply Run',     'Eastgate Fuel Depot',             'High',     CURDATE() - INTERVAL 10 DAY, CURDATE() - INTERVAL 9 DAY, 'Aborted', 'Aborted: storm and hostile activity made approach unsafe.');

-- ---------------------------------------------------- MISSION ASSIGNMENTS (23)
INSERT INTO Mission_Assignments (mission_id, team_id, assigned_date, completion_status) VALUES
(1,  1, CURDATE() - INTERVAL 61 DAY, 'Completed'),
(2,  3, CURDATE() - INTERVAL 51 DAY, 'Completed'),
(2,  1, CURDATE() - INTERVAL 51 DAY, 'Completed'),
(3,  6, CURDATE() - INTERVAL 46 DAY, 'Completed'),
(3,  2, CURDATE() - INTERVAL 46 DAY, 'Completed'),
(4,  4, CURDATE() - INTERVAL 41 DAY, 'Completed'),
(5,  1, CURDATE() - INTERVAL 36 DAY, 'Failed'),
(5,  2, CURDATE() - INTERVAL 36 DAY, 'Failed'),
(6,  5, CURDATE() - INTERVAL 31 DAY, 'Completed'),
(7,  2, CURDATE() - INTERVAL 29 DAY, 'Completed'),
(8,  5, CURDATE() - INTERVAL 23 DAY, 'Completed'),
(9,  6, CURDATE() - INTERVAL 19 DAY, 'Completed'),
(9,  7, CURDATE() - INTERVAL 19 DAY, 'Completed'),
(10, 1, CURDATE() - INTERVAL 14 DAY, 'In Progress'),
(11, 3, CURDATE() - INTERVAL 6 DAY,  'In Progress'),
(12, 4, CURDATE() - INTERVAL 5 DAY,  'In Progress'),
(12, 7, CURDATE() - INTERVAL 5 DAY,  'In Progress'),
(13, 2, CURDATE() - INTERVAL 3 DAY,  'In Progress'),
(14, 1, CURDATE(),                   'Assigned'),
(15, 6, CURDATE(),                   'Assigned'),
(16, 1, CURDATE() - INTERVAL 11 DAY, 'Failed'),
(16, 4, CURDATE() - INTERVAL 11 DAY, 'Failed'),
(4,  7, CURDATE() - INTERVAL 41 DAY, 'Completed');

-- ------------------------------------------------------- MEDICAL RECORDS (23)
-- Inserted chronologically per survivor; the LAST record decides health_status
INSERT INTO Medical_Records (survivor_id, injury_type, infection_level, treatment, medical_status, recorded_date) VALUES
(13, 'Laceration - left thigh',          'None',     'Stitched and bandaged; wound cleaned.',                    'Stable',          CURDATE() - INTERVAL 20 DAY),
(22, 'Fractured rib',                    'None',     'Rib binding and painkillers; bed rest 3 weeks.',          'Stable',          CURDATE() - INTERVAL 25 DAY),
(29, 'Food poisoning',                   'None',     'IV fluids and oral rehydration.',                          'Recovered',       CURDATE() - INTERVAL 30 DAY),
(15, 'Hypothermia',                      'None',     'Warm fluids, blankets, monitored overnight.',              'Recovered',       CURDATE() - INTERVAL 40 DAY),
(5,  'Deep cut - right palm',            'Low',      'Sutures and antibiotic course.',                           'Stable',          CURDATE() - INTERVAL 18 DAY),
(27, 'Smoke inhalation',                 'None',     'Oxygen therapy and rest.',                                 'Recovered',       CURDATE() - INTERVAL 15 DAY),
(20, 'Crush injury - left foot',         'None',     'Splint and elevation; no weight-bearing.',                 'Under Treatment', CURDATE() - INTERVAL 16 DAY),
(30, 'Lower back strain',                'None',     'Rest and analgesics.',                                     'Stable',          CURDATE() - INTERVAL 14 DAY),
(4,  'Sprained ankle',                   'None',     'Compression bandage and rest.',                            'Under Treatment', CURDATE() - INTERVAL 12 DAY),
(2,  'Needle-stick exposure',            'Low',      'Prophylactic antibiotics; monitored 14 days.',             'Stable',          CURDATE() - INTERVAL 11 DAY),
(26, 'Animal attack - dog bite',         'Low',      'Rabies shot, sutures and antibiotics.',                    'Stable',          CURDATE() - INTERVAL 10 DAY),
(24, 'Infected wound - right calf',      'Moderate', 'Antibiotics plus Anti-T serum dose 1.',                    'Under Treatment', CURDATE() - INTERVAL 9 DAY),
(13, 'Laceration follow-up',             'None',     'Stitches removed; wound healed.',                          'Recovered',       CURDATE() - INTERVAL 8 DAY),
(12, 'Dehydration and exhaustion',       'None',     'IV fluids and 48h rest.',                                  'Recovered',       CURDATE() - INTERVAL 21 DAY),
(18, 'Burn injury - both hands',         'None',     'Burn dressing, daily cleaning.',                           'Under Treatment', CURDATE() - INTERVAL 7 DAY),
(21, 'Scratch from walker',              'Moderate', '72h quarantine; antiviral prophylaxis started.',           'Quarantined',     CURDATE() - INTERVAL 6 DAY),
(31, 'Gunshot graze - left arm',         'Low',      'Wound irrigation, antibiotics, sterile dressing.',         'Under Treatment', CURDATE() - INTERVAL 5 DAY),
(9,  'Zombie bite - right ankle',        'High',     'Isolation; Anti-T serum dose 1.',                          'Quarantined',     CURDATE() - INTERVAL 4 DAY),
(5,  'Deep cut follow-up',               'None',     'Sutures removed; fully healed.',                           'Recovered',       CURDATE() - INTERVAL 4 DAY),
(7,  'Zombie bite - left forearm',       'High',     'Wound cauterised; Anti-T serum dose 1; isolation ward.',   'Critical',        CURDATE() - INTERVAL 3 DAY),
(10, 'Zombie bite - left shoulder',      'Critical', 'Amputation considered; Anti-T serum dose 2.',              'Critical',        CURDATE() - INTERVAL 2 DAY),
(9,  'Zombie bite follow-up',            'Moderate', 'Serum dose 2 given; fever subsiding, condition improving.','Under Treatment', CURDATE() - INTERVAL 1 DAY),
(32, 'Zombie bite - right hand',         'High',     'Isolated in medical bay; awaiting serum delivery.',        'Critical',        CURDATE() - INTERVAL 1 DAY);

-- -------------------------------------------- RESOURCE TRANSACTIONS (130+)
-- (a) Opening stockpile: one Collection row per shelter x resource (112 rows).
--     Quantities range from 40% to 320% of the minimum level, so some
--     shelters start below their minimum -> realistic low-stock alerts.
INSERT INTO Resource_Transactions (shelter_id, resource_id, transaction_type, quantity, transaction_date, description)
SELECT s.shelter_id, r.resource_id, 'Collection',
       GREATEST(1, ROUND(r.minimum_stock_level * (0.4 + ((s.shelter_id * 5 + r.resource_id * 3) % 9) * 0.35))),
       NOW() - INTERVAL 180 DAY,
       'Opening stockpile - initial inventory count'
FROM Shelters s CROSS JOIN Resources r;

-- (b) Collections from scavenging missions
INSERT INTO Resource_Transactions (shelter_id, resource_id, transaction_type, quantity, transaction_date, description) VALUES
(1, 1,  'Collection', 120, NOW() - INTERVAL 20 DAY,  'Warehouse Food Haul - first convoy'),
(1, 3,  'Collection', 300, NOW() - INTERVAL 57 DAY,  'Operation Clear Water - pumping station haul'),
(3, 5,  'Collection', 40,  NOW() - INTERVAL 47 DAY,  'Pharmacy Sweep Downtown'),
(3, 6,  'Collection', 10,  NOW() - INTERVAL 47 DAY,  'Pharmacy Sweep Downtown - serum vials'),
(2, 11, 'Collection', 60,  NOW() - INTERVAL 44 DAY,  'Armory crates recovered at Greenfield School'),
(5, 8,  'Collection', 150, NOW() - INTERVAL 70 DAY,  'Harbour fuel barrels'),
(6, 2,  'Collection', 80,  NOW() - INTERVAL 35 DAY,  'Farm harvest - grain'),
(4, 9,  'Collection', 10,  NOW() - INTERVAL 25 DAY,  'Salvaged from factory stores'),
(7, 4,  'Collection', 20,  NOW() - INTERVAL 18 DAY,  'Radio-tower supply cache'),
(8, 7,  'Collection', 15,  NOW() - INTERVAL 12 DAY,  'Metro station first-aid cabinets');

-- (c) Daily consumption (spread across ~6 months -> monthly chart)
INSERT INTO Resource_Transactions (shelter_id, resource_id, transaction_type, quantity, transaction_date, description) VALUES
(1, 1, 'Consumption', 28, NOW() - INTERVAL 150 DAY, 'Monthly food rations issued'),
(1, 1, 'Consumption', 28, NOW() - INTERVAL 60 DAY,  'Monthly food rations issued'),
(2, 1, 'Consumption', 28, NOW() - INTERVAL 120 DAY, 'Monthly food rations issued'),
(2, 1, 'Consumption', 28, NOW() - INTERVAL 30 DAY,  'Monthly food rations issued'),
(3, 1, 'Consumption', 28, NOW() - INTERVAL 90 DAY,  'Monthly food rations issued'),
(3, 1, 'Consumption', 28, NOW() - INTERVAL 15 DAY,  'Monthly food rations issued'),
(4, 1, 'Consumption', 28, NOW() - INTERVAL 100 DAY, 'Monthly food rations issued'),
(4, 1, 'Consumption', 28, NOW() - INTERVAL 5 DAY,   'Monthly food rations issued'),
(1, 3, 'Consumption', 70, NOW() - INTERVAL 140 DAY, 'Drinking water usage'),
(1, 3, 'Consumption', 70, NOW() - INTERVAL 45 DAY,  'Drinking water usage'),
(2, 3, 'Consumption', 70, NOW() - INTERVAL 110 DAY, 'Drinking water usage'),
(2, 3, 'Consumption', 70, NOW() - INTERVAL 10 DAY,  'Drinking water usage'),
(5, 3, 'Consumption', 70, NOW() - INTERVAL 80 DAY,  'Drinking water usage'),
(5, 3, 'Consumption', 70, NOW() - INTERVAL 3 DAY,   'Drinking water usage'),
(6, 3, 'Consumption', 70, NOW() - INTERVAL 130 DAY, 'Drinking water usage'),
(6, 3, 'Consumption', 70, NOW() - INTERVAL 22 DAY,  'Drinking water usage'),
(1, 8, 'Consumption', 40, NOW() - INTERVAL 75 DAY,  'Generator fuel burn'),
(4, 8, 'Consumption', 40, NOW() - INTERVAL 40 DAY,  'Generator fuel burn'),
(6, 8, 'Consumption', 40, NOW() - INTERVAL 8 DAY,   'Generator fuel burn'),
(3, 5, 'Consumption', 8,  NOW() - INTERVAL 28 DAY,  'Antibiotic courses dispensed'),
(2, 5, 'Consumption', 8,  NOW() - INTERVAL 9 DAY,   'Antibiotic courses dispensed'),
(2, 11,'Consumption', 10, NOW() - INTERVAL 27 DAY,  'Ammunition used - hospital horde cull'),
(5, 11,'Consumption', 10, NOW() - INTERVAL 33 DAY,  'Ammunition used - perimeter defence');

-- (d) Inter-shelter transfers: each goes through the procedure so that both
--     ledger rows are written inside a single database transaction.
CALL sp_transfer_resource(1, 2, 3, 60, 'Camp Hope water shortage');
CALL sp_transfer_resource(3, 8, 5, 12, 'Bunker 13 medical supplies');
CALL sp_transfer_resource(6, 5, 2, 20, 'Grain for Lighthouse Point');
CALL sp_transfer_resource(3, 7, 6, 5,  'Serum for Summit Watch');

-- Optional sanity checks (run manually):
-- SELECT shelter_name, capacity, current_population FROM Shelters;
-- SELECT * FROM vw_low_stock ORDER BY severity, stock_pct LIMIT 10;
