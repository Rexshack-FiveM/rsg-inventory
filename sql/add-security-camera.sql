-- The security camera (2.17.0) for a server that already has items. rsg-cctv adds it by itself; without that resource run this once
-- and restart rsg-inventory.
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('security_camera', 'Security camera', 450, 5, 'Use it at your home or business to put it on a wall. Watch it on your phone.', NULL, NULL, '{"close":true}');
