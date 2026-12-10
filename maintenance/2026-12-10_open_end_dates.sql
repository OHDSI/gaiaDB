-- For databases created before attr_end_date became optional (open-ended rows: the record has not ended).
--
-- New databases get this from sql/01_init_schema.sql. An existing database keeps the NOT NULL constraints on
-- backbone.attr_index and backbone.attr_template until this is run. The working.attr_<table_id> tables are created
-- with CREATE TABLE ... AS TABLE, which copies no constraints, so they need no change.
--
-- Run it in psql as the database owner. It is safe to run twice. Then reload the functions
-- (sql/04_spatial_join_functions.sql and sql/08_point_source_functions.sql).

BEGIN;
ALTER TABLE backbone.attr_index    ALTER COLUMN attr_end_date DROP NOT NULL;
ALTER TABLE backbone.attr_template ALTER COLUMN attr_end_date DROP NOT NULL;
COMMIT;
