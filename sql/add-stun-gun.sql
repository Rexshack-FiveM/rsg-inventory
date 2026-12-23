-- The stun gun (2.12.0) for a server that already has items. rsg-police adds it by itself; without that resource run this once
-- and restart rsg-inventory.
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('weapon_stungun', 'Stun gun', 230, 1, 'Brings somebody down without killing them.', NULL, NULL, '{"weapon":{"hash":"WEAPON_STUNGUN"}}');
