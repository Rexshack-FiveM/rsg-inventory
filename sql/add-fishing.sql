-- The fishing items (2.16.0) for a server that already has items. rsg-fishing adds them by itself; without that resource run this once
-- and restart rsg-inventory.
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('fishing_rod', 'Fishing rod', 600, 1, 'For the shore, lakes and smaller fish. Use it to start fishing.', NULL, NULL, '{"close":true}');
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('deepsea_rod', 'Deep-sea rod', 1800, 1, 'Strong enough for tuna and marlin. Use it to start fishing.', NULL, NULL, '{"close":true}');
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('bait_worm', 'Worm', 5, 100, 'Bait. Loved by freshwater fish.', NULL, NULL, NULL);
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('bait_shrimp', 'Bait shrimp', 15, 100, 'Bait. Good along the coast.', NULL, NULL, NULL);
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('bait_squid', 'Bait squid', 40, 100, 'Bait for big fish in deep water.', NULL, NULL, NULL);
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('fish_bass', 'Largemouth bass', 500, 10, NULL, NULL, NULL, NULL);
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('fish_carp', 'Common carp', 1500, 10, NULL, NULL, NULL, NULL);
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('fish_catfish', 'Channel catfish', 1000, 10, NULL, NULL, NULL, NULL);
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('fish_giantbass', 'Giant sea bass', 10000, 10, NULL, NULL, NULL, NULL);
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('fish_halibut', 'California halibut', 2000, 10, NULL, NULL, NULL, NULL);
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('fish_mackerel', 'Pacific mackerel', 300, 10, NULL, NULL, NULL, NULL);
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('fish_mahi', 'Mahi-mahi', 4000, 10, NULL, NULL, NULL, NULL);
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('fish_perch', 'Surfperch', 300, 10, NULL, NULL, NULL, NULL);
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('fish_seabass', 'Kelp bass', 600, 10, NULL, NULL, NULL, NULL);
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('fish_stingray', 'Stingray', 3000, 10, NULL, NULL, NULL, NULL);
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('fish_sturgeon', 'White sturgeon', 9000, 10, NULL, NULL, NULL, NULL);
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('fish_trout', 'Rainbow trout', 400, 10, NULL, NULL, NULL, NULL);
INSERT IGNORE INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES ('fish_yellowtail', 'Yellowtail', 4000, 10, NULL, NULL, NULL, NULL);
