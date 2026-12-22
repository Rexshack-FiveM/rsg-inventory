-- Realistic item weights (2.8.1) for a server that already has items. Run it once, then restart rsg-inventory.
-- An item is only changed while it still has the old default weight, so weights you set yourself are kept.
UPDATE rsg_items SET weight = 400 WHERE name = 'bread' AND weight = 200;
UPDATE rsg_items SET weight = 50 WHERE name = 'bandage' AND weight = 100;
UPDATE rsg_items SET weight = 200 WHERE name = 'phone' AND weight = 300;
UPDATE rsg_items SET weight = 50 WHERE name = 'lockpick' AND weight = 100;
UPDATE rsg_items SET weight = 2000 WHERE name = 'outfitbag' AND weight = 1000;
UPDATE rsg_items SET weight = 900 WHERE name = 'backpack' AND weight = 500;
UPDATE rsg_items SET weight = 12 WHERE name = 'ammo_9' AND weight = 8;
