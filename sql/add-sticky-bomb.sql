-- The sticky bomb (2.9.0) for a server that already has items. rsg-securityvan adds it by itself; without that resource run this once
-- and restart rsg-inventory.
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('weapon_stickybomb', 'Sticky bomb', 600, 5, 'Throw it, get clear, then press G.', NULL, NULL, '{"weapon":{"explosion":2,"hash":"WEAPON_STICKYBOMB","throwable":true}}');
