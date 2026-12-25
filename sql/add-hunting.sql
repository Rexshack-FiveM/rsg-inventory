-- The hunting items (2.14.0) for a server that already has items. rsg-hunting adds them by itself; without that resource run this once
-- and restart rsg-inventory.
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('weapon_huntingrifle', 'Hunting rifle', 6500, 1, 'A bolt-action rifle with a scope. For hunting.', NULL, NULL, '{"weapon":{"ammo":"ammo_rifle","clip":5,"hash":"WEAPON_SNIPERRIFLE","wear":0.2}}');
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('ammo_rifle', '7.62 mm rounds', 25, 100, 'Rifle ammunition.', NULL, NULL, NULL);
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('elk_call', 'Elk call', 100, 1, 'Blow it and wait. Elk nearby may come and look.', NULL, NULL, '{"close":true}');
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('pelt_deer', 'Elk pelt', 4000, 5, NULL, NULL, NULL, NULL);
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('pelt_boar', 'Boar hide', 3500, 5, NULL, NULL, NULL, NULL);
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('pelt_coyote', 'Coyote pelt', 1200, 10, NULL, NULL, NULL, NULL);
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('pelt_mtlion', 'Mountain lion pelt', 4500, 5, NULL, NULL, NULL, NULL);
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('meat_deer', 'Venison', 1000, 20, NULL, NULL, NULL, NULL);
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('meat_boar', 'Boar meat', 1000, 20, NULL, NULL, NULL, NULL);
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('meat_coyote', 'Coyote meat', 1000, 20, NULL, NULL, NULL, NULL);
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('meat_mtlion', 'Mountain lion meat', 1000, 20, NULL, NULL, NULL, NULL);
