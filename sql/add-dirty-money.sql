-- Dirty money (2.19.0) for a server that already has items. rsg-inventory adds it by itself on start; this is only for servers that do that by hand.
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('dirty_money', 'Dirty money', 0, 1000000000, 'Money from a crime. Nobody takes it until it has been washed.', 'dirty_money.webp', NULL, NULL);
