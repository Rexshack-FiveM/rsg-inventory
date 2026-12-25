-- The drones (2.13.0) for a server that already has items. rsg-drone adds them by itself; without that resource run this once
-- and restart rsg-inventory.
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('drone', 'Camera drone', 900, 1, 'Use it outside to fly it and look through its camera. The battery charges in your pocket.', NULL, NULL, '{"close":true}');
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('police_drone', 'Police drone', 1400, 1, 'For officers on duty. Its camera scans people for wanted suspects.', NULL, NULL, '{"close":true}');
