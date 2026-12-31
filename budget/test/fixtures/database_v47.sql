-- A database as Kashew 3.1.0 (database version 47) makes it, with made-up data.
-- Used by test/database_upgrade_test.dart. Never change this file to make a test
-- pass: it stands for the backups people already have. When a release raises the
-- database version, add a second file for the new version.
PRAGMA user_version = 47;

CREATE TABLE "wallets" ("wallet_pk" TEXT NOT NULL,
  "name" TEXT NOT NULL,
  "colour" TEXT NULL,
  "icon_name" TEXT NULL,
  "date_created" INTEGER NOT NULL,
  "date_time_modified" INTEGER NULL DEFAULT 1790000000,
  "order" INTEGER NOT NULL,
  "currency" TEXT NULL,
  "currency_format" TEXT NULL,
  "decimals" INTEGER NOT NULL DEFAULT 2,
  "home_page_widget_display" TEXT NULL DEFAULT NULL,
  "is_credit" INTEGER NOT NULL DEFAULT 0 CHECK ("is_credit" IN (0, 1)),
  "credit_limit" REAL NULL, PRIMARY KEY ("wallet_pk"));
CREATE TABLE "categories" ("category_pk" TEXT NOT NULL,
  "name" TEXT NOT NULL,
  "colour" TEXT NULL,
  "icon_name" TEXT NULL,
  "emoji_icon_name" TEXT NULL,
  "date_created" INTEGER NOT NULL,
  "date_time_modified" INTEGER NULL DEFAULT 1790000000,
  "order" INTEGER NOT NULL,
  "income" INTEGER NOT NULL DEFAULT 0 CHECK ("income" IN (0, 1)),
  "method_added" INTEGER NULL,
  "main_category_pk" TEXT NULL DEFAULT NULL REFERENCES categories (category_pk), PRIMARY KEY ("category_pk"));
CREATE TABLE "objectives" ("objective_pk" TEXT NOT NULL,
  "type" INTEGER NOT NULL DEFAULT 0,
  "name" TEXT NOT NULL,
  "amount" REAL NOT NULL,
  "order" INTEGER NOT NULL,
  "colour" TEXT NULL,
  "date_created" INTEGER NOT NULL,
  "end_date" INTEGER NULL,
  "date_time_modified" INTEGER NULL DEFAULT 1790000000,
  "icon_name" TEXT NULL,
  "emoji_icon_name" TEXT NULL,
  "income" INTEGER NOT NULL DEFAULT 0 CHECK ("income" IN (0, 1)),
  "pinned" INTEGER NOT NULL DEFAULT 1 CHECK ("pinned" IN (0, 1)),
  "archived" INTEGER NOT NULL DEFAULT 0 CHECK ("archived" IN (0, 1)),
  "wallet_fk" TEXT NOT NULL DEFAULT '0' REFERENCES wallets (wallet_pk), PRIMARY KEY ("objective_pk"));
CREATE TABLE "transactions" ("transaction_pk" TEXT NOT NULL,
  "paired_transaction_fk" TEXT NULL DEFAULT NULL REFERENCES transactions (transaction_pk),
  "name" TEXT NOT NULL,
  "amount" REAL NOT NULL,
  "note" TEXT NOT NULL,
  "category_fk" TEXT NOT NULL REFERENCES categories (category_pk),
  "sub_category_fk" TEXT NULL DEFAULT NULL REFERENCES categories (category_pk),
  "wallet_fk" TEXT NOT NULL DEFAULT '0' REFERENCES wallets (wallet_pk),
  "date_created" INTEGER NOT NULL,
  "date_time_modified" INTEGER NULL DEFAULT 1790000000,
  "original_date_due" INTEGER NULL DEFAULT 1790000000,
  "income" INTEGER NOT NULL DEFAULT 0 CHECK ("income" IN (0, 1)),
  "period_length" INTEGER NULL,
  "reoccurrence" INTEGER NULL,
  "end_date" INTEGER NULL,
  "upcoming_transaction_notification" INTEGER NULL DEFAULT 1 CHECK ("upcoming_transaction_notification" IN (0, 1)),
  "type" INTEGER NULL,
  "paid" INTEGER NOT NULL DEFAULT 0 CHECK ("paid" IN (0, 1)),
  "created_another_future_transaction" INTEGER NULL DEFAULT 0 CHECK ("created_another_future_transaction" IN (0, 1)),
  "skip_paid" INTEGER NOT NULL DEFAULT 0 CHECK ("skip_paid" IN (0, 1)),
  "method_added" INTEGER NULL,
  "transaction_owner_email" TEXT NULL,
  "transaction_original_owner_email" TEXT NULL,
  "shared_key" TEXT NULL,
  "shared_old_key" TEXT NULL,
  "shared_status" INTEGER NULL,
  "shared_date_updated" INTEGER NULL,
  "shared_reference_budget_pk" TEXT NULL,
  "objective_fk" TEXT NULL REFERENCES objectives (objective_pk),
  "objective_loan_fk" TEXT NULL REFERENCES objectives (objective_pk),
  "budget_fks_exclude" TEXT NULL, PRIMARY KEY ("transaction_pk"));
CREATE TABLE "budgets" ("budget_pk" TEXT NOT NULL,
  "name" TEXT NOT NULL,
  "amount" REAL NOT NULL,
  "colour" TEXT NULL,
  "start_date" INTEGER NOT NULL,
  "end_date" INTEGER NOT NULL,
  "wallet_fks" TEXT NULL,
  "category_fks" TEXT NULL,
  "category_fks_exclude" TEXT NULL,
  "income" INTEGER NOT NULL DEFAULT 0 CHECK ("income" IN (0, 1)),
  "archived" INTEGER NOT NULL DEFAULT 0 CHECK ("archived" IN (0, 1)),
  "added_transactions_only" INTEGER NOT NULL DEFAULT 0 CHECK ("added_transactions_only" IN (0, 1)),
  "period_length" INTEGER NOT NULL,
  "reoccurrence" INTEGER NULL,
  "date_created" INTEGER NOT NULL,
  "date_time_modified" INTEGER NULL DEFAULT 1790000000,
  "pinned" INTEGER NOT NULL DEFAULT 0 CHECK ("pinned" IN (0, 1)),
  "order" INTEGER NOT NULL,
  "wallet_fk" TEXT NOT NULL DEFAULT '0' REFERENCES wallets (wallet_pk),
  "budget_transaction_filters" TEXT NULL DEFAULT NULL,
  "member_transaction_filters" TEXT NULL DEFAULT NULL,
  "shared_key" TEXT NULL,
  "shared_owner_member" INTEGER NULL,
  "shared_date_updated" INTEGER NULL,
  "shared_members" TEXT NULL,
  "shared_all_members_ever" TEXT NULL,
  "is_absolute_spending_limit" INTEGER NOT NULL DEFAULT 0 CHECK ("is_absolute_spending_limit" IN (0, 1)), PRIMARY KEY ("budget_pk"));
CREATE TABLE "category_budget_limits" ("category_limit_pk" TEXT NOT NULL,
  "category_fk" TEXT NOT NULL REFERENCES categories (category_pk),
  "budget_fk" TEXT NOT NULL REFERENCES budgets (budget_pk),
  "amount" REAL NOT NULL,
  "date_time_modified" INTEGER NULL DEFAULT 1790000000,
  "wallet_fk" TEXT NOT NULL DEFAULT '0' REFERENCES wallets (wallet_pk), PRIMARY KEY ("category_limit_pk"));
CREATE TABLE "associated_titles" ("associated_title_pk" TEXT NOT NULL,
  "category_fk" TEXT NOT NULL REFERENCES categories (category_pk),
  "title" TEXT NOT NULL,
  "date_created" INTEGER NOT NULL,
  "date_time_modified" INTEGER NULL DEFAULT 1790000000,
  "order" INTEGER NOT NULL,
  "is_exact_match" INTEGER NOT NULL DEFAULT 0 CHECK ("is_exact_match" IN (0, 1)), PRIMARY KEY ("associated_title_pk"));
CREATE TABLE "app_settings" ("settings_pk" INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
  "settings_j_s_o_n" TEXT NOT NULL,
  "date_updated" INTEGER NOT NULL);
CREATE TABLE "scanner_templates" ("scanner_template_pk" TEXT NOT NULL,
  "date_created" INTEGER NOT NULL,
  "date_time_modified" INTEGER NULL DEFAULT 1790000000,
  "template_name" TEXT NOT NULL,
  "contains" TEXT NOT NULL,
  "title_transaction_before" TEXT NOT NULL,
  "title_transaction_after" TEXT NOT NULL,
  "amount_transaction_before" TEXT NOT NULL,
  "amount_transaction_after" TEXT NOT NULL,
  "default_category_fk" TEXT NOT NULL REFERENCES categories (category_pk),
  "wallet_fk" TEXT NOT NULL DEFAULT '0' REFERENCES wallets (wallet_pk),
  "ignore" INTEGER NOT NULL DEFAULT 0 CHECK ("ignore" IN (0, 1)), PRIMARY KEY ("scanner_template_pk"));
CREATE TABLE "delete_logs" ("delete_log_pk" TEXT NOT NULL,
  "entry_pk" TEXT NOT NULL,
  "type" INTEGER NOT NULL,
  "date_time_modified" INTEGER NOT NULL DEFAULT 1790000000, PRIMARY KEY ("delete_log_pk"));

INSERT INTO wallets VALUES
  ('0', 'बैंक', '0xff1b447a', NULL, 1735689600, 1790000000, 0, 'inr', NULL, 2, '[0,1]', 0, NULL),
  ('w-usd', 'Travel card', NULL, NULL, 1735689601, NULL, 1, 'usd', NULL, 2, NULL, 1, 2500.5),
  ('w-btc', 'Coins', NULL, 'coin.png', 1735689602, 1790000000, 2, 'btc', NULL, 8, NULL, 0, NULL);
INSERT INTO categories VALUES
  ('0', 'Balance Correction', NULL, 'charts.png', NULL, 1735689600, 1790000000, 0, 0, NULL, NULL),
  ('c-food', 'Food', '0xffff9800', 'cutlery.png', NULL, 1735689600, 1790000000, 1, 0, NULL, NULL),
  ('c-chai', 'Chai ☕', NULL, NULL, '☕', 1735689600, 1790000000, 2, 0, NULL, 'c-food'),
  ('c-pay', 'Salary', NULL, 'coin.png', NULL, 1735689600, NULL, 3, 1, NULL, NULL);
INSERT INTO objectives VALUES
  ('o-trip', 0, 'Amritsar', 25000.5, 0, NULL, 1735689600, 1800000000, 1790000000, NULL, '✈️', 1, 1, 0, '0'),
  ('o-loan', 1, 'Lent to a friend', 0, 1, '0xff00ff00', 1735689600, NULL, 1790000000, NULL, NULL, 1, 0, 1, 'w-usd');
INSERT INTO budgets VALUES
  ('b-month', 'Monthly', 10000, NULL, 1735689600, 1738281600, NULL, '["c-food"]', NULL, 0, 0, 0, 1, 3, 1735689600, 1790000000, 1, 0, '0', NULL, NULL, NULL, NULL, NULL, NULL, NULL, 0),
  ('b-trip', 'Trip', 500.75, '0xffff0000', 1764547200, 1765152000, '["w-usd"]', NULL, '["c-pay"]', 0, 1, 1, 1, 0, 1735689600, NULL, 0, 1, 'w-usd', NULL, NULL, NULL, NULL, NULL, NULL, NULL, 1);
INSERT INTO category_budget_limits VALUES
  ('l-1', 'c-food', 'b-month', 4000.25, 1790000000, '0');
INSERT INTO transactions
  (transaction_pk, paired_transaction_fk, name, amount, note, category_fk, sub_category_fk, wallet_fk,
   date_created, date_time_modified, original_date_due, income, period_length, reoccurrence, end_date,
   upcoming_transaction_notification, type, paid, created_another_future_transaction, skip_paid,
   shared_reference_budget_pk, objective_fk, objective_loan_fk, budget_fks_exclude) VALUES
  ('t-plain', NULL, 'Chai', -20, '', 'c-food', 'c-chai', '0', 1764550000, 1790000000, 1764550000, 0, NULL, NULL, NULL, 1, NULL, 1, 0, 0, NULL, NULL, NULL, NULL),
  ('t-text', NULL, 'It''s "₹" & 日本', -0.1, 'Line 1' || char(10) || 'line 2', 'c-food', NULL, '0', 1764550001, NULL, NULL, 0, NULL, NULL, NULL, NULL, NULL, 1, NULL, 0, 'b-trip', NULL, NULL, '["b-month"]'),
  ('t-large', NULL, 'Salary', 999999999999, '', 'c-pay', NULL, '0', 1764550002, 1790000000, NULL, 1, NULL, NULL, NULL, 1, NULL, 1, 0, 0, NULL, NULL, NULL, NULL),
  ('t-small', NULL, '', -0.00000001, '', 'c-food', NULL, 'w-btc', 1764550003, 1790000000, NULL, 0, NULL, NULL, NULL, 1, NULL, 1, 0, 0, NULL, NULL, NULL, NULL),
  ('t-repeat', NULL, 'Rent', -12000, '', 'c-food', NULL, '0', 1798700000, 1790000000, 1798700000, 0, 1, 3, 1830000000, 0, 2, 0, 0, 0, NULL, NULL, NULL, NULL),
  ('t-upcoming', NULL, 'Ticket', -300, '', 'c-food', NULL, 'w-usd', 1798700001, 1790000000, NULL, 0, NULL, NULL, NULL, 1, 0, 0, 1, 1, NULL, 'o-trip', NULL, NULL),
  ('t-refund', NULL, 'Refund', 50.55, '', 'c-food', NULL, '0', 1764550004, 1790000000, NULL, 1, NULL, NULL, NULL, 1, 5, 1, 0, 0, NULL, NULL, NULL, NULL),
  ('t-lent', NULL, 'Lent', -100, '', 'c-food', NULL, 'w-usd', 1764550005, 1790000000, NULL, 0, NULL, NULL, NULL, 1, 3, 1, 0, 0, NULL, NULL, 'o-loan', NULL),
  ('t-out', NULL, 'Transfer', -1000, '', '0', NULL, '0', 1764550030, 1790000000, NULL, 0, NULL, NULL, NULL, 1, NULL, 1, 0, 0, NULL, NULL, NULL, NULL),
  ('t-in', 't-out', 'Transfer', 11.9, '', '0', NULL, 'w-usd', 1764550031, 1790000000, NULL, 1, NULL, NULL, NULL, 1, NULL, 1, 0, 0, NULL, NULL, NULL, NULL);
INSERT INTO associated_titles VALUES
  ('a-1', 'c-food', 'Chai', 1735689600, 1790000000, 0, 1);
INSERT INTO app_settings VALUES
  (1, '{"selectedWalletPk":"0","username":""}', 1790000000);
INSERT INTO scanner_templates VALUES
  ('s-1', 1735689600, 1790000000, 'Bank', 'paid', 'to ', ' on', 'Rs ', ' ', 'c-food', '0', 0);
INSERT INTO delete_logs VALUES
  ('d-1', 'gone', 4, 1790000000);
