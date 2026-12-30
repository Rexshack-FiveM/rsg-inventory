-- The toolbox (2.28.0) for a server that already has items. rsg-mechanic adds it by itself; without that resource it does nothing.
-- By hand: run this once and restart rsg-inventory.
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('toolbox', 'Toolbox', 5000, 1, 'Repairs your own vehicle completely. Good for ten repairs.', NULL, NULL, '{"close":true,"use":{"consume":0,"serverEvent":"rsg-mechanic:server:toolbox"}}');
