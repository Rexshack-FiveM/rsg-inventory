-- The blowtorch (2.11.0) for a server that already has items. rsg-paletoheist adds it by itself; without that resource run this once
-- and restart rsg-inventory.
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('blowtorch', 'Blowtorch', 1200, 2, 'Burns through a steel gate once, for example the one in front of the vault in Paleto Bay.', NULL, NULL, NULL);
