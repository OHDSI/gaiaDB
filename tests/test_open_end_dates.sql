-- Tests for open-ended attribute rows (attr_end_date IS NULL: the record has not ended)
-- Covers: working.spatial_join_from_catalog, working.spatial_join_nearest_from_catalog
--
-- Run against a fully initialized gaiaDB instance:
--   psql -U postgres -d gaiacore -f tests/test_open_end_dates.sql
--
-- Fixture (EPSG:5070 metres from an origin near downtown Los Angeles): sites A (0, 0) and D (5000, 5000).
-- Each has a value for 2014 (A 10, D 100), closed, and a value from 2015-01-01 (A 15, D 105) that is made
-- open-ended after the load. backbone.attr_index keeps the end date 2015-12-31: a join that still fell back
-- to it would end the open rows there.
-- Everything rolls back when the suite finishes.
--
-- Output: PASS / FAIL lines via RAISE NOTICE.

BEGIN;

CREATE OR REPLACE FUNCTION _assert(description TEXT, condition BOOLEAN)
RETURNS VOID AS $$
BEGIN
    IF condition THEN
        RAISE NOTICE 'PASS: %', description;
    ELSE
        RAISE NOTICE 'FAIL: %', description;
    END IF;
END;
$$ LANGUAGE plpgsql;

-- position in the fixture (metres east and north of the origin) to a lon/lat point
CREATE OR REPLACE FUNCTION _pt(dx DOUBLE PRECISION, dy DOUBLE PRECISION, srid INTEGER DEFAULT 4326)
RETURNS GEOMETRY AS $$
    SELECT ST_Transform(ST_SetSRID(ST_MakePoint(-2025500 + dx, 1463500 + dy), 5070), srid);
$$ LANGUAGE sql IMMUTABLE;

-- -------------------------------------------------------------------------
-- Schema: the end date is optional
-- -------------------------------------------------------------------------
SELECT _assert('schema: attr_end_date is nullable on backbone.attr_index and backbone.attr_template',
    (SELECT count(*) = 2 FROM information_schema.columns
     WHERE table_schema = 'backbone' AND table_name IN ('attr_index', 'attr_template')
       AND column_name = 'attr_end_date' AND is_nullable = 'YES'));

-- -------------------------------------------------------------------------
-- Fixture
-- -------------------------------------------------------------------------
CREATE TABLE public.test_open (
    ogc_fid serial PRIMARY KEY, geom geometry(Point, 4269), site_id integer, open_val jsonb, geom_local geometry(Point, 4269));
INSERT INTO public.test_open (geom, site_id, open_val, geom_local)
SELECT _pt(x, y, 4269), id, jsonb_build_object('2014-01-01/2014-12-31', v, '2015-01-01/2015-12-31', v + 5), _pt(x, y, 4269)
FROM (VALUES (1, 0, 0, 10), (4, 5000, 5000, 100)) AS m(id, x, y, v);

-- Persons (domain 1147314), all 200 m from site A.
-- 910001: there from 2014 to mid 2016. 910002: there only in 2016, after the end date in attr_index. 910003: there only in 2013.
INSERT INTO working.location (location_id, geom, longitude, latitude)
SELECT id, g, ST_X(g), ST_Y(g) FROM (VALUES (910001, _pt(200, 0)), (910002, _pt(200, 0)), (910003, _pt(200, 0))) AS l(id, g);
INSERT INTO working.location_history (location_id, relationship_type_concept_id, domain_id, entity_id, start_date, end_date) VALUES
    (910001, 2052496995, 1147314, 910001, '2014-01-01', '2016-06-30'),
    (910002, 2052496995, 1147314, 910002, '2016-01-01', '2016-06-30'),
    (910003, 2052496995, 1147314, 910003, '2013-01-01', '2013-12-31');

SELECT backbone.gdsc_load_variable($${
  "table_id": "test_open", "variable_id": "open_val", "geom_type": "point", "table_description": "test sites", "geom_label": "site_id", "description": "test value",
  "concept_id": "2052499839", "start_date": "2014-01-01", "end_date": "2015-12-31", "source": "test"}$$::jsonb);

-- the values from 2015-01-01 have not ended
UPDATE working.attr_test_open SET attr_end_date = NULL WHERE attr_start_date = '2015-01-01';

SELECT _assert('fixture: two open-ended rows, two closed rows',
    (SELECT count(*) FILTER (WHERE attr_end_date IS NULL) = 2 AND count(*) FILTER (WHERE attr_end_date IS NOT NULL) = 2
     FROM working.attr_test_open));

-- -------------------------------------------------------------------------
-- Spatial join (a 500 m buffer around each site)
-- -------------------------------------------------------------------------
SELECT working.spatial_join_from_catalog('open_val', 'test_open', 'ST_Within', 500);

SELECT _assert('spatial join: a closed row keeps its own end; an open row ends with the location period, not with the attr_index end date',
    (SELECT array_agg(value_as_number::float8 || ':' || exposure_start_date::text || '/' || exposure_end_date::text ORDER BY exposure_start_date)
          = ARRAY['10:2014-01-01/2014-12-31', '15:2015-01-01/2016-06-30']
     FROM working.external_exposure WHERE person_id = 910001));
SELECT _assert('spatial join: a location period after the attr_index end date still meets the open row',
    (SELECT array_agg(value_as_number::float8 || ':' || exposure_start_date::text || '/' || exposure_end_date::text)
          = ARRAY['15:2016-01-01/2016-06-30']
     FROM working.external_exposure WHERE person_id = 910002));
SELECT _assert('spatial join: a location period before the open row starts gets nothing',
    NOT EXISTS (SELECT 1 FROM working.external_exposure WHERE person_id = 910003));
SELECT _assert('spatial join: no far-future date is written',
    NOT EXISTS (SELECT 1 FROM working.external_exposure WHERE exposure_end_date > '2016-06-30' OR exposure_end_date IS NULL));

DELETE FROM working.external_exposure;

-- -------------------------------------------------------------------------
-- Nearest point
-- -------------------------------------------------------------------------
SELECT working.spatial_join_nearest_from_catalog('open_val', 'test_open', 1, NULL, 2, FALSE);

SELECT _assert('nearest: a closed window keeps its own end; an open window ends with the location period',
    (SELECT array_agg(value_as_number::float8 || ':' || exposure_start_date::text || '/' || exposure_end_date::text ORDER BY exposure_start_date)
          = ARRAY['10:2014-01-01/2014-12-31', '15:2015-01-01/2016-06-30']
     FROM working.external_exposure WHERE person_id = 910001));
SELECT _assert('nearest: a location period after the attr_index end date still meets the open window',
    (SELECT array_agg(value_as_number::float8 || ':' || exposure_start_date::text || '/' || exposure_end_date::text)
          = ARRAY['15:2016-01-01/2016-06-30']
     FROM working.external_exposure WHERE person_id = 910002));
SELECT _assert('nearest: a location period before the open window starts gets nothing',
    NOT EXISTS (SELECT 1 FROM working.external_exposure WHERE person_id = 910003));

ROLLBACK;
