-- The sleeping gas (2.10.0) for a server that already has items. rsg-jewelheist adds it by itself; without that resource run this once
-- and restart rsg-inventory.
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('sleeping_gas', 'Sleeping gas', 500, 5, 'For an air vent. Use it to mark the way to the roof of the Vangelico jewel store.', NULL, NULL, NULL);
