-- Tests for recipe ingestion (sql/08b_recipe_ingestion.sql)
-- Covers: backbone.is_recipe, recipe_profile, recipe_validity, recipe_attaches_to, recipe_missing_number,
--         recipe_concept_id, recipe_data_type, and the rows load_jsonld_file() writes to data_source, variable_source,
--         geom_index and attr_index for a recipe, plus the errors a recipe must raise. The recipes are copies of
--         OHDSI/gaiaCatalog schema/recipes (the four examples) and schema/recipes/schema-i-bases (a boundary set, a
--         table that attaches to it, and a mapping recipe), profile https://w3id.org/ohdsi/gaia/recipe/0.1.
--
-- Run against a fully initialized gaiaDB instance:
--   psql -U postgres -d gaiacore -f tests/test_recipe_ingestion.sql
--
-- Everything rolls back when the suite finishes.
-- Output: PASS / FAIL lines via RAISE NOTICE.

BEGIN;

CREATE OR REPLACE FUNCTION _assert(description TEXT, condition BOOLEAN)
RETURNS VOID AS $$
BEGIN
    IF condition THEN RAISE NOTICE 'PASS: %', description; ELSE RAISE NOTICE 'FAIL: %', description; END IF;
END;
$$ LANGUAGE plpgsql;

-- true when running the statement raises an error whose message contains the text
CREATE OR REPLACE FUNCTION _raises(p_sql TEXT, p_text TEXT)
RETURNS BOOLEAN AS $$
BEGIN
    EXECUTE p_sql;
    RETURN FALSE;
EXCEPTION WHEN OTHERS THEN
    RETURN position(p_text in SQLERRM) > 0;
END;
$$ LANGUAGE plpgsql;


-- -------------------------------------------------------------------------
-- the recipes
-- -------------------------------------------------------------------------
CREATE TEMP TABLE _recipes (name TEXT PRIMARY KEY, doc TEXT);
INSERT INTO _recipes VALUES ('mdc_2021_nlcd_land_cover', $r${"@context":{"schema":"http://schema.org/","cdif":"https://w3id.org/cdif/","cdi":"http://ddialliance.org/Specification/DDI-CDI/1.0/RDF/","geocr":"http://mlcommons.org/croissant/geocr/","geosparql":"http://www.opengis.net/ont/geosparql#","dcterms":"http://purl.org/dc/terms/","spdx":"http://spdx.org/rdf/terms#","gaia":"https://w3id.org/ohdsi/gaia/"},"@id":"https://w3id.org/ohdsi/gaia/recipe/mdc_2021_nlcd_land_cover","@type":["schema:Dataset"],"schema:identifier":{"@type":["schema:PropertyValue"],"schema:propertyID":{"@id":"https://w3id.org/ohdsi/gaia/recipe/"},"schema:value":"mdc_2021_nlcd_land_cover"},"schema:name":"2021 Miami-Dade NLCD Land Cover","schema:version":"2026-10-17","schema:license":["https://creativecommons.org/publicdomain/mark/1.0/"],"gaia:representation":"raster","geosparql:crs":{"@id":"http://www.opengis.net/def/crs/EPSG/0/4326"},"geocr:spatialResolution":{"schema:value":30,"schema:unitCode":"http://qudt.org/vocab/unit/M"},"gaia:validity":{"gaia:start":"2021","gaia:end":"2021","gaia:layout":"single"},"gaia:updateFrequency":"never","schema:variableMeasured":[{"@id":"https://w3id.org/ohdsi/gaia/recipe/mdc_2021_nlcd_land_cover/var/lc","@type":["schema:PropertyValue","cdi:InstanceVariable"],"schema:name":"lc","schema:description":"Classified land cover (NLCD 2021, contiguous US legend)","cdif:role":"Measure","cdif:physicalDataType":"uint8","gaia:band":1,"gaia:valueDomain":[{"gaia:code":"11","gaia:label":"Open Water"},{"gaia:code":"12","gaia:label":"Perennial Ice/Snow"},{"gaia:code":"21","gaia:label":"Developed, Open Space"},{"gaia:code":"22","gaia:label":"Developed, Low Intensity"},{"gaia:code":"23","gaia:label":"Developed, Medium Intensity"},{"gaia:code":"24","gaia:label":"Developed, High Intensity"},{"gaia:code":"31","gaia:label":"Barren Land"},{"gaia:code":"41","gaia:label":"Deciduous Forest"},{"gaia:code":"42","gaia:label":"Evergreen Forest"},{"gaia:code":"43","gaia:label":"Mixed Forest"},{"gaia:code":"52","gaia:label":"Shrub/Scrub"},{"gaia:code":"71","gaia:label":"Grassland/Herbaceous"},{"gaia:code":"81","gaia:label":"Pasture/Hay"},{"gaia:code":"82","gaia:label":"Cultivated Crops"},{"gaia:code":"90","gaia:label":"Woody Wetlands"},{"gaia:code":"95","gaia:label":"Emergent Herbaceous Wetlands"}]}],"gaia:files":[{"gaia:path":"mdc_2021_nlcd_land_cover.tif"}],"gaia:derivation":{"gaia:method":"clip","gaia:inputs":["us_2021_nlcd_land_cover","fl_2022_tl_cousub"],"gaia:parameters":{"cutline":{"recipe":"fl_2022_tl_cousub","filter":[{"column":"countyfp","operator":"=","value":"086"}]}}},"schema:subjectOf":{"dcterms:conformsTo":[{"@id":"https://w3id.org/cdif/core/2.0"},{"@id":"https://w3id.org/cdif/discovery/2.0"},{"@id":"https://w3id.org/cdif/data_description/2.0"},{"@id":"https://w3id.org/ohdsi/gaia/recipe/0.1"}]}}$r$);
INSERT INTO _recipes VALUES ('mdc_hospitals', $r${"@context":{"schema":"http://schema.org/","cdif":"https://w3id.org/cdif/","cdi":"http://ddialliance.org/Specification/DDI-CDI/1.0/RDF/","geocr":"http://mlcommons.org/croissant/geocr/","geosparql":"http://www.opengis.net/ont/geosparql#","dcterms":"http://purl.org/dc/terms/","spdx":"http://spdx.org/rdf/terms#","gaia":"https://w3id.org/ohdsi/gaia/"},"@id":"https://w3id.org/ohdsi/gaia/recipe/mdc_hospitals","@type":["schema:Dataset"],"schema:identifier":{"@type":["schema:PropertyValue"],"schema:propertyID":{"@id":"https://w3id.org/ohdsi/gaia/recipe/"},"schema:value":"mdc_hospitals"},"schema:name":"Miami-Dade Hospitals","schema:version":"2026-10-17","schema:license":["https://creativecommons.org/publicdomain/mark/1.0/"],"gaia:representation":"vector","geosparql:crs":{"@id":"http://www.opengis.net/def/crs/EPSG/0/4326"},"gaia:geometryType":"point","gaia:labelColumn":"name","gaia:geomSpec":{"distinct":false,"select":{"geom_source_value":{"column":"objectid"},"geom_source_coding":{"constant":"mdc_hospitals objectid"},"geom_name":{"column":"name"}}},"gaia:validity":{"gaia:static":true},"gaia:updateFrequency":"as_needed","schema:variableMeasured":[{"@id":"https://w3id.org/ohdsi/gaia/recipe/mdc_hospitals/var/objectid","@type":["schema:PropertyValue","cdi:InstanceVariable"],"schema:name":"objectid","cdif:role":"UnitIdentifier","cdif:physicalDataType":"int4","schema:minValue":1,"schema:maxValue":28},{"@id":"https://w3id.org/ohdsi/gaia/recipe/mdc_hospitals/var/name","@type":["schema:PropertyValue","cdi:InstanceVariable"],"schema:name":"name","cdif:role":"Descriptor","cdif:physicalDataType":"varchar"},{"@id":"https://w3id.org/ohdsi/gaia/recipe/mdc_hospitals/var/zipcode","@type":["schema:PropertyValue","cdi:InstanceVariable"],"schema:name":"zipcode","cdif:role":"Attribute","cdif:physicalDataType":"int4","schema:minValue":33012,"schema:maxValue":33189}],"cdif:hasPrimaryKey":{"@type":["cdif:Key"],"cdif:isComposedOf":[{"@type":["cdi:ComponentPosition"],"cdi:indexes":{"@id":"https://w3id.org/ohdsi/gaia/recipe/mdc_hospitals/var/objectid"},"cdi:value":1}]},"gaia:retrieval":{"gaia:method":"arcgis_featureserver","gaia:url":"https://services.arcgis.com/8Pc9XBTAsYuxx9Ny/arcgis/rest/services/Hospital_gdb/FeatureServer/0/query?where=1%3D1&outFields=*&outSR=4326&f=json"},"schema:subjectOf":{"dcterms:conformsTo":[{"@id":"https://w3id.org/cdif/core/2.0"},{"@id":"https://w3id.org/cdif/discovery/2.0"},{"@id":"https://w3id.org/cdif/data_description/2.0"},{"@id":"https://w3id.org/ohdsi/gaia/recipe/0.1"}]}}$r$);
INSERT INTO _recipes VALUES ('synthetic_raster_annual', $r${"@context":{"schema":"http://schema.org/","cdif":"https://w3id.org/cdif/","cdi":"http://ddialliance.org/Specification/DDI-CDI/1.0/RDF/","geocr":"http://mlcommons.org/croissant/geocr/","geosparql":"http://www.opengis.net/ont/geosparql#","dcterms":"http://purl.org/dc/terms/","spdx":"http://spdx.org/rdf/terms#","gaia":"https://w3id.org/ohdsi/gaia/"},"@id":"https://w3id.org/ohdsi/gaia/recipe/synthetic_raster_annual","@type":["schema:Dataset"],"schema:identifier":{"@type":["schema:PropertyValue"],"schema:propertyID":{"@id":"https://w3id.org/ohdsi/gaia/recipe/"},"schema:value":"synthetic_raster_annual"},"schema:name":"Simulated annual exposure rasters","schema:version":"2026-11-13","schema:license":["https://creativecommons.org/publicdomain/zero/1.0/"],"gaia:representation":"raster","geosparql:crs":{"@id":"http://www.opengis.net/def/crs/EPSG/0/5070"},"geocr:spatialResolution":{"schema:value":250,"schema:unitCode":"http://qudt.org/vocab/unit/M"},"geocr:temporalResolution":"P1Y","gaia:validity":{"gaia:start":"2014","gaia:end":"2019","gaia:layout":"file_per_period"},"gaia:updateFrequency":"never","schema:variableMeasured":[{"@id":"https://w3id.org/ohdsi/gaia/recipe/synthetic_raster_annual/var/pm25_annual","@type":["schema:PropertyValue","cdi:InstanceVariable"],"schema:name":"pm25_annual","schema:description":"Simulated annual exposure at the cell centre","schema:propertyID":[{"@id":"https://athena.ohdsi.org/search-terms/terms/2052499839"}],"cdif:role":"Measure","cdif:physicalDataType":"float32","schema:unitCode":"http://qudt.org/vocab/unit/MicroGM-PER-M3","gaia:missing":["-9999"],"gaia:band":1}],"gaia:files":[{"gaia:path":"synthetic_raster_annual_2014.tif","gaia:period":{"gaia:start":"2014","gaia:end":"2014"},"spdx:checksum":"sha256:ef213ba4c7a3e69aeeda46ddea813e65ab72a21466542859cf079c21a18e8b17"},{"gaia:path":"synthetic_raster_annual_2015.tif","gaia:period":{"gaia:start":"2015","gaia:end":"2015"},"spdx:checksum":"sha256:becb32b88479815d6ee9111bf3f2fb471bd91e393b32669c1badff72516b5059"},{"gaia:path":"synthetic_raster_annual_2016.tif","gaia:period":{"gaia:start":"2016","gaia:end":"2016"},"spdx:checksum":"sha256:7aabf051d8883140d28d493d474377b320c3fab2a168f8a971c0bb7ce52371a1"},{"gaia:path":"synthetic_raster_annual_2017.tif","gaia:period":{"gaia:start":"2017","gaia:end":"2017"},"spdx:checksum":"sha256:e781b81d588ddc6a18106fa65cbfdf27b0c64b7d18e37796095e98f7cf3cf943"},{"gaia:path":"synthetic_raster_annual_2018.tif","gaia:period":{"gaia:start":"2018","gaia:end":"2018"},"spdx:checksum":"sha256:27f274a846ee055f6aead084a3fcdc5cc131b5dda2acb44834a4453b774f384a"},{"gaia:path":"synthetic_raster_annual_2019.tif","gaia:period":{"gaia:start":"2019","gaia:end":"2019"},"spdx:checksum":"sha256:1f45681ec031daa2eb8c60dd12a96c2e7c27c05e8dc64abf3e70815d5e8e4c3a"}],"gaia:retrieval":{"gaia:method":"download","gaia:url":"https://raw.githubusercontent.com/OHDSI/GIS/main/syntheticDataGIS/raster/data"},"schema:subjectOf":{"dcterms:conformsTo":[{"@id":"https://w3id.org/cdif/core/2.0"},{"@id":"https://w3id.org/cdif/discovery/2.0"},{"@id":"https://w3id.org/cdif/data_description/2.0"},{"@id":"https://w3id.org/ohdsi/gaia/recipe/0.1"}]}}$r$);
INSERT INTO _recipes VALUES ('us_2014_2019_monthly_pm25_by_county_cdc', $r${"@context":{"schema":"http://schema.org/","cdif":"https://w3id.org/cdif/","cdi":"http://ddialliance.org/Specification/DDI-CDI/1.0/RDF/","geocr":"http://mlcommons.org/croissant/geocr/","geosparql":"http://www.opengis.net/ont/geosparql#","dcterms":"http://purl.org/dc/terms/","spdx":"http://spdx.org/rdf/terms#","gaia":"https://w3id.org/ohdsi/gaia/"},"@id":"https://w3id.org/ohdsi/gaia/recipe/us_2014_2019_monthly_pm25_by_county_cdc","@type":["schema:Dataset"],"schema:identifier":{"@type":["schema:PropertyValue"],"schema:propertyID":{"@id":"https://w3id.org/ohdsi/gaia/recipe/"},"schema:value":"us_2014_2019_monthly_pm25_by_county_cdc"},"schema:name":"2014-2019 CDC PM 2.5 Monthly Predictions for US Counties","schema:version":"2026-10-09","schema:license":["https://opendatacommons.org/licenses/by/1-0/"],"gaia:representation":"table","geosparql:crs":{"@id":"http://www.opengis.net/def/crs/EPSG/0/4269"},"geocr:temporalResolution":"P1M","gaia:validity":{"gaia:start":"2014-01","gaia:end":"2019-12","gaia:layout":"jsonb_series"},"gaia:updateFrequency":"never","schema:variableMeasured":[{"@id":"https://w3id.org/ohdsi/gaia/recipe/us_2014_2019_monthly_pm25_by_county_cdc/var/statefips","@type":["schema:PropertyValue","cdi:InstanceVariable"],"schema:name":"statefips","cdif:role":"Attribute","cdif:physicalDataType":"varchar"},{"@id":"https://w3id.org/ohdsi/gaia/recipe/us_2014_2019_monthly_pm25_by_county_cdc/var/countyfips","@type":["schema:PropertyValue","cdi:InstanceVariable"],"schema:name":"countyfips","cdif:role":"Attribute","cdif:physicalDataType":"varchar"},{"@id":"https://w3id.org/ohdsi/gaia/recipe/us_2014_2019_monthly_pm25_by_county_cdc/var/geoid","@type":["schema:PropertyValue","cdi:InstanceVariable"],"schema:name":"geoid","cdif:role":"UnitIdentifier","cdif:physicalDataType":"varchar"},{"@id":"https://w3id.org/ohdsi/gaia/recipe/us_2014_2019_monthly_pm25_by_county_cdc/var/pm25_max_pred","@type":["schema:PropertyValue","cdi:InstanceVariable"],"schema:name":"pm25_max_pred","schema:description":"Maximum predicted PM2.5","schema:propertyID":[{"@id":"https://athena.ohdsi.org/search-terms/terms/2052499839"}],"cdif:role":"Measure","cdif:physicalDataType":"jsonb","gaia:attachesTo":["us_2019_county_tl"],"schema:unitCode":"http://qudt.org/vocab/unit/MicroGM-PER-M3","gaia:validity":{"gaia:start":"2014-01","gaia:end":"2019-12","gaia:layout":"jsonb_series"}},{"@id":"https://w3id.org/ohdsi/gaia/recipe/us_2014_2019_monthly_pm25_by_county_cdc/var/pm25_med_pred","@type":["schema:PropertyValue","cdi:InstanceVariable"],"schema:name":"pm25_med_pred","schema:description":"Median predicted PM2.5","schema:propertyID":[{"@id":"https://athena.ohdsi.org/search-terms/terms/2052499839"}],"cdif:role":"Measure","cdif:physicalDataType":"jsonb","gaia:attachesTo":["us_2019_county_tl"],"schema:unitCode":"http://qudt.org/vocab/unit/MicroGM-PER-M3","gaia:validity":{"gaia:start":"2014-01","gaia:end":"2019-12","gaia:layout":"jsonb_series"}},{"@id":"https://w3id.org/ohdsi/gaia/recipe/us_2014_2019_monthly_pm25_by_county_cdc/var/pm25_mean_pred","@type":["schema:PropertyValue","cdi:InstanceVariable"],"schema:name":"pm25_mean_pred","schema:description":"Mean predicted PM2.5","schema:propertyID":[{"@id":"https://athena.ohdsi.org/search-terms/terms/2052499839"}],"cdif:role":"Measure","cdif:physicalDataType":"jsonb","gaia:attachesTo":["us_2019_county_tl"],"schema:unitCode":"http://qudt.org/vocab/unit/MicroGM-PER-M3","gaia:validity":{"gaia:start":"2014-01","gaia:end":"2019-12","gaia:layout":"jsonb_series"}},{"@id":"https://w3id.org/ohdsi/gaia/recipe/us_2014_2019_monthly_pm25_by_county_cdc/var/pm25_pop_pred","@type":["schema:PropertyValue","cdi:InstanceVariable"],"schema:name":"pm25_pop_pred","schema:description":"Population-weighted predicted PM2.5","schema:propertyID":[{"@id":"https://athena.ohdsi.org/search-terms/terms/2052499839"}],"cdif:role":"Measure","cdif:physicalDataType":"jsonb","gaia:attachesTo":["us_2019_county_tl"],"schema:unitCode":"http://qudt.org/vocab/unit/MicroGM-PER-M3","gaia:validity":{"gaia:start":"2014-01","gaia:end":"2019-12","gaia:layout":"jsonb_series"}}],"cdif:hasPrimaryKey":{"@type":["cdif:Key"],"cdif:isComposedOf":[{"@type":["cdi:ComponentPosition"],"cdi:indexes":{"@id":"https://w3id.org/ohdsi/gaia/recipe/us_2014_2019_monthly_pm25_by_county_cdc/var/geoid"},"cdi:value":1}]},"gaia:retrieval":{"gaia:method":"api_query","gaia:url":"https://data.cdc.gov/api/v3/views/53mz-4zqd/query.csv","gaia:credential":"CDC_APP_TOKEN"},"schema:subjectOf":{"dcterms:conformsTo":[{"@id":"https://w3id.org/cdif/core/2.0"},{"@id":"https://w3id.org/cdif/discovery/2.0"},{"@id":"https://w3id.org/cdif/data_description/2.0"},{"@id":"https://w3id.org/ohdsi/gaia/recipe/0.1"}]}}$r$);
INSERT INTO _recipes VALUES ('us_2018_county_tl', $r${"@context":{"schema":"http://schema.org/","cdif":"https://w3id.org/cdif/","cdi":"http://ddialliance.org/Specification/DDI-CDI/1.0/RDF/","geocr":"http://mlcommons.org/croissant/geocr/","geosparql":"http://www.opengis.net/ont/geosparql#","dcterms":"http://purl.org/dc/terms/","spdx":"http://spdx.org/rdf/terms#","gaia":"https://w3id.org/ohdsi/gaia/","dcat":"http://www.w3.org/ns/dcat#","prov":"http://www.w3.org/ns/prov#"},"@id":"https://w3id.org/ohdsi/gaia/recipe/us_2018_county_tl","@type":["schema:Dataset"],"schema:identifier":{"@type":["schema:PropertyValue"],"schema:propertyID":{"@id":"https://w3id.org/ohdsi/gaia/recipe/"},"schema:value":"us_2018_county_tl"},"schema:name":"TIGER/Line counties 2018","schema:version":"2026-11-19","schema:license":["https://creativecommons.org/publicdomain/mark/1.0/"],"gaia:representation":"vector","gaia:validity":{"gaia:start":"2018","gaia:end":"2018"},"gaia:updateFrequency":"never","gaia:retrieval":{"gaia:method":"download_unzip","gaia:url":"https://www2.census.gov/geo/tiger/TIGER2018/COUNTY/tl_2018_us_county.zip"},"schema:subjectOf":{"dcterms:conformsTo":[{"@id":"https://w3id.org/cdif/core/2.0"},{"@id":"https://w3id.org/cdif/discovery/2.0"},{"@id":"https://w3id.org/cdif/data_description/2.0"},{"@id":"https://w3id.org/ohdsi/gaia/recipe/0.1"}],"@id":"https://w3id.org/ohdsi/gaia/recipe/us_2018_county_tl/metadata","@type":["schema:Dataset"],"schema:additionalType":[{"@id":"dcat:CatalogRecord"}],"schema:about":{"@id":"https://w3id.org/ohdsi/gaia/recipe/us_2018_county_tl"},"schema:dateModified":"2026-11-19"},"geosparql:crs":{"@id":"http://www.opengis.net/def/crs/EPSG/0/4269"},"gaia:geometryType":"multipolygon","gaia:labelColumn":"NAME","gaia:files":[{"gaia:path":"tl_2018_us_county.shp","gaia:sha256":"85e7430567ec47c399e112a0f2fcc19779fbce79dce86cba6ea159256b77d01b"}],"schema:variableMeasured":[{"@id":"https://w3id.org/ohdsi/gaia/recipe/us_2018_county_tl/var/GEOID","@type":["schema:PropertyValue","cdi:InstanceVariable"],"schema:name":"GEOID","cdif:role":"UnitIdentifier","cdif:physicalDataType":"varchar"},{"@id":"https://w3id.org/ohdsi/gaia/recipe/us_2018_county_tl/var/NAME","@type":["schema:PropertyValue","cdi:InstanceVariable"],"schema:name":"NAME","cdif:role":"Descriptor","cdif:physicalDataType":"varchar"}],"gaia:geomSpec":{"distinct":false,"select":{"geom_source_value":{"column":"GEOID"},"geom_source_coding":{"constant":"GEOID"},"geom_name":{"first_present":["NAME","NAMELSAD"]}}},"schema:dateModified":"2026-11-19","schema:distribution":[{"@type":["schema:DataDownload"],"schema:contentUrl":"https://www2.census.gov/geo/tiger/TIGER2018/COUNTY/tl_2018_us_county.zip"}]}$r$);
INSERT INTO _recipes VALUES ('us_2018_county_svi_cdc', $r${"@context":{"schema":"http://schema.org/","cdif":"https://w3id.org/cdif/","cdi":"http://ddialliance.org/Specification/DDI-CDI/1.0/RDF/","geocr":"http://mlcommons.org/croissant/geocr/","geosparql":"http://www.opengis.net/ont/geosparql#","dcterms":"http://purl.org/dc/terms/","spdx":"http://spdx.org/rdf/terms#","gaia":"https://w3id.org/ohdsi/gaia/","dcat":"http://www.w3.org/ns/dcat#","prov":"http://www.w3.org/ns/prov#"},"@id":"https://w3id.org/ohdsi/gaia/recipe/us_2018_county_svi_cdc","@type":["schema:Dataset"],"schema:identifier":{"@type":["schema:PropertyValue"],"schema:propertyID":{"@id":"https://w3id.org/ohdsi/gaia/recipe/"},"schema:value":"us_2018_county_svi_cdc"},"schema:name":"CDC/ATSDR Social Vulnerability Index 2018, US counties","schema:version":"2026-11-19","schema:license":["https://creativecommons.org/publicdomain/mark/1.0/"],"gaia:representation":"table","gaia:validity":{"gaia:start":"2018","gaia:end":"2018"},"gaia:updateFrequency":"never","gaia:retrieval":{"gaia:method":"download_unzip","gaia:url":"https://svi.cdc.gov/Documents/Data/2018/db/states_counties/SVI_2018_US_county.zip"},"schema:subjectOf":{"dcterms:conformsTo":[{"@id":"https://w3id.org/cdif/core/2.0"},{"@id":"https://w3id.org/cdif/discovery/2.0"},{"@id":"https://w3id.org/cdif/data_description/2.0"},{"@id":"https://w3id.org/ohdsi/gaia/recipe/0.1"}],"@id":"https://w3id.org/ohdsi/gaia/recipe/us_2018_county_svi_cdc/metadata","@type":["schema:Dataset"],"schema:additionalType":[{"@id":"dcat:CatalogRecord"}],"schema:about":{"@id":"https://w3id.org/ohdsi/gaia/recipe/us_2018_county_svi_cdc"},"schema:dateModified":"2026-11-19"},"gaia:files":[{"gaia:path":"SVI2018_US_county.gdb","gaia:sha256":"82d310a4f408826bec4b26c27482dbcdc344264e823b5641ecb542f9033c25f8"}],"schema:variableMeasured":[{"@id":"https://w3id.org/ohdsi/gaia/recipe/us_2018_county_svi_cdc/var/FIPS","@type":["schema:PropertyValue","cdi:InstanceVariable"],"schema:name":"FIPS","cdif:role":"UnitIdentifier","cdif:physicalDataType":"varchar"},{"@id":"https://w3id.org/ohdsi/gaia/recipe/us_2018_county_svi_cdc/var/AREA_SQMI","@type":["schema:PropertyValue","cdi:InstanceVariable"],"schema:name":"AREA_SQMI","cdif:role":"Measure","cdif:physicalDataType":"float8","gaia:attachesTo":["us_2018_county_tl"],"gaia:attrSpec":{"select":{"attr_source_value":{"constant":"AREA_SQMI"},"value_source_value":{"column":"AREA_SQMI"},"value_as_number":{"column":"AREA_SQMI"},"attr_start_date":{"constant":"2018-01-01"},"attr_end_date":{"constant":"2018-12-31"}},"join":{"key":{"parts":[{"column":"FIPS"}]}}}},{"@id":"https://w3id.org/ohdsi/gaia/recipe/us_2018_county_svi_cdc/var/E_TOTPOP","@type":["schema:PropertyValue","cdi:InstanceVariable"],"schema:name":"E_TOTPOP","cdif:role":"Measure","cdif:physicalDataType":"float8","gaia:attachesTo":["us_2018_county_tl"],"gaia:attrSpec":{"select":{"attr_source_value":{"constant":"E_TOTPOP"},"value_source_value":{"column":"E_TOTPOP"},"value_as_number":{"column":"E_TOTPOP"},"attr_start_date":{"constant":"2018-01-01"},"attr_end_date":{"constant":"2018-12-31"}},"join":{"key":{"parts":[{"column":"FIPS"}]}}}},{"@id":"https://w3id.org/ohdsi/gaia/recipe/us_2018_county_svi_cdc/var/M_TOTPOP","@type":["schema:PropertyValue","cdi:InstanceVariable"],"schema:name":"M_TOTPOP","cdif:role":"Measure","cdif:physicalDataType":"float8","gaia:attachesTo":["us_2018_county_tl"],"gaia:attrSpec":{"select":{"attr_source_value":{"constant":"M_TOTPOP"},"value_source_value":{"column":"M_TOTPOP"},"value_as_number":{"column":"M_TOTPOP"},"attr_start_date":{"constant":"2018-01-01"},"attr_end_date":{"constant":"2018-12-31"}},"join":{"key":{"parts":[{"column":"FIPS"}]}}}},{"@id":"https://w3id.org/ohdsi/gaia/recipe/us_2018_county_svi_cdc/var/E_HU","@type":["schema:PropertyValue","cdi:InstanceVariable"],"schema:name":"E_HU","cdif:role":"Measure","cdif:physicalDataType":"float8","gaia:attachesTo":["us_2018_county_tl"],"gaia:attrSpec":{"select":{"attr_source_value":{"constant":"E_HU"},"value_source_value":{"column":"E_HU"},"value_as_number":{"column":"E_HU"},"attr_start_date":{"constant":"2018-01-01"},"attr_end_date":{"constant":"2018-12-31"}},"join":{"key":{"parts":[{"column":"FIPS"}]}}}},{"@id":"https://w3id.org/ohdsi/gaia/recipe/us_2018_county_svi_cdc/var/M_HU","@type":["schema:PropertyValue","cdi:InstanceVariable"],"schema:name":"M_HU","cdif:role":"Measure","cdif:physicalDataType":"float8","gaia:attachesTo":["us_2018_county_tl"],"gaia:attrSpec":{"select":{"attr_source_value":{"constant":"M_HU"},"value_source_value":{"column":"M_HU"},"value_as_number":{"column":"M_HU"},"attr_start_date":{"constant":"2018-01-01"},"attr_end_date":{"constant":"2018-12-31"}},"join":{"key":{"parts":[{"column":"FIPS"}]}}}}],"schema:dateModified":"2026-11-19","schema:distribution":[{"@type":["schema:DataDownload"],"schema:contentUrl":"https://svi.cdc.gov/Documents/Data/2018/db/states_counties/SVI_2018_US_county.zip"}]}$r$);
INSERT INTO _recipes VALUES ('us_census_state_codes', $r${"@context":{"schema":"http://schema.org/","cdif":"https://w3id.org/cdif/","cdi":"http://ddialliance.org/Specification/DDI-CDI/1.0/RDF/","geocr":"http://mlcommons.org/croissant/geocr/","geosparql":"http://www.opengis.net/ont/geosparql#","dcterms":"http://purl.org/dc/terms/","spdx":"http://spdx.org/rdf/terms#","gaia":"https://w3id.org/ohdsi/gaia/","dcat":"http://www.w3.org/ns/dcat#","prov":"http://www.w3.org/ns/prov#"},"@id":"https://w3id.org/ohdsi/gaia/recipe/us_census_state_codes","@type":["schema:Dataset"],"schema:identifier":{"@type":["schema:PropertyValue"],"schema:propertyID":{"@id":"https://w3id.org/ohdsi/gaia/recipe/"},"schema:value":"us_census_state_codes"},"schema:name":"U.S. Census Bureau state codes (FIPS code to postal abbreviation)","schema:version":"undated (the file states no version)","schema:publisher":{"@type":["schema:Organization"],"schema:name":"U.S. Census Bureau"},"gaia:representation":"mapping","gaia:mapSpec":{"from":{"system":"USPS postal abbreviation","value":{"column":"STUSAB"}},"to":{"system":"Census state FIPS","value":{"column":"STATE"}}},"gaia:read":{"delimiter":"|"},"gaia:retrieval":{"gaia:method":"download","gaia:url":"https://www2.census.gov/geo/docs/reference/state.txt"},"schema:subjectOf":{"dcterms:conformsTo":[{"@id":"https://w3id.org/cdif/core/2.0"},{"@id":"https://w3id.org/cdif/discovery/2.0"},{"@id":"https://w3id.org/cdif/data_description/2.0"},{"@id":"https://w3id.org/ohdsi/gaia/recipe/0.1"}],"@id":"https://w3id.org/ohdsi/gaia/recipe/us_census_state_codes/metadata","@type":["schema:Dataset"],"schema:additionalType":[{"@id":"dcat:CatalogRecord"}],"schema:about":{"@id":"https://w3id.org/ohdsi/gaia/recipe/us_census_state_codes"},"schema:dateModified":"2026-11-20"},"gaia:files":[{"gaia:path":"state.txt","gaia:sha256":"bea4e03f71a1fa0045ae732aabad11fa541e5932b071c2369bb0d325e8cba5a0"}],"schema:dateModified":"2026-11-21","schema:distribution":[{"@type":["schema:DataDownload"],"schema:contentUrl":"https://www2.census.gov/geo/docs/reference/state.txt"}],"schema:variableMeasured":[{"@id":"https://w3id.org/ohdsi/gaia/recipe/us_census_state_codes/var/STATE","@type":["schema:PropertyValue","cdi:InstanceVariable"],"schema:name":"STATE","cdif:role":"UnitIdentifier","cdif:physicalDataType":"varchar"},{"@id":"https://w3id.org/ohdsi/gaia/recipe/us_census_state_codes/var/STUSAB","@type":["schema:PropertyValue","cdi:InstanceVariable"],"schema:name":"STUSAB","cdif:role":"UnitIdentifier","cdif:physicalDataType":"varchar"},{"@id":"https://w3id.org/ohdsi/gaia/recipe/us_census_state_codes/var/STATE_NAME","@type":["schema:PropertyValue","cdi:InstanceVariable"],"schema:name":"STATE_NAME","cdif:role":"Descriptor","cdif:physicalDataType":"varchar"},{"@id":"https://w3id.org/ohdsi/gaia/recipe/us_census_state_codes/var/STATENS","@type":["schema:PropertyValue","cdi:InstanceVariable"],"schema:name":"STATENS","cdif:role":"UnitIdentifier","cdif:physicalDataType":"varchar"}],"schema:license":["https://w3id.org/ohdsi/gaia/license/not-stated"],"schema:conditionsOfAccess":["US federal government work (U.S. Census Bureau). No terms are stated on https://www.census.gov/about/policies/citation.html, read 2026-11-21. Treated as public domain in the United States (inference, not the publisher's statement)."]}$r$);

-- -------------------------------------------------------------------------
-- helpers
-- -------------------------------------------------------------------------
SELECT _assert('is_recipe: true for each recipe',
    (SELECT bool_and(backbone.is_recipe(doc::jsonb)) FROM _recipes));
SELECT _assert('is_recipe: false for a flat JSON-LD document, a document with no conformsTo, an empty object, and another profile',
    NOT backbone.is_recipe('{"@id":"https://x/y","name":"y"}'::jsonb)
    AND NOT backbone.is_recipe('{"schema:subjectOf":{"dcterms:conformsTo":[{"@id":"https://w3id.org/cdif/core/2.0"}]}}'::jsonb)
    AND NOT backbone.is_recipe('{}'::jsonb)
    AND NOT backbone.is_recipe('{"schema:subjectOf":{"dcterms:conformsTo":[{"@id":"https://w3id.org/ohdsi/gaia/recipe/0.2"}]}}'::jsonb));
SELECT _assert('recipe_profile: the declared Gaia recipe profile, 0.1 first; NULL for a flat document',
    backbone.recipe_profile('{"schema:subjectOf":{"dcterms:conformsTo":[{"@id":"https://w3id.org/cdif/core/2.0"},{"@id":"https://w3id.org/ohdsi/gaia/recipe/0.2"}]}}'::jsonb)
        = 'https://w3id.org/ohdsi/gaia/recipe/0.2'
    AND (SELECT bool_and(backbone.recipe_profile(doc::jsonb) = 'https://w3id.org/ohdsi/gaia/recipe/0.1') FROM _recipes)
    AND backbone.recipe_profile('{"@id":"https://x/y","name":"y"}'::jsonb) IS NULL);

SELECT _assert('recipe_validity: a period gives its first and last day',
    (SELECT start_date = '2014-01-01' AND end_date = '2019-12-31'
     FROM backbone.recipe_validity('{"gaia:start":"2014-01","gaia:end":"2019-12"}'::jsonb)));
SELECT _assert('recipe_validity: static gives the static period',
    (SELECT start_date = '1900-01-01' AND end_date = '2100-12-31' FROM backbone.recipe_validity('{"gaia:static":true}'::jsonb)));
SELECT _assert('recipe_validity: nothing or nonsense gives NULL',
    (SELECT start_date IS NULL AND end_date IS NULL FROM backbone.recipe_validity(NULL))
    AND (SELECT start_date IS NULL FROM backbone.recipe_validity('{"gaia:start":"soon","gaia:end":"later"}'::jsonb)));

SELECT _assert('recipe_attaches_to: the boundary sets the variables attach to, once each; empty when none',
    backbone.recipe_attaches_to((SELECT doc::jsonb FROM _recipes WHERE name = 'us_2018_county_svi_cdc')) = ARRAY['us_2018_county_tl']
    AND backbone.recipe_attaches_to('{"schema:variableMeasured":[{"gaia:attachesTo":["a","b"]},{"gaia:attachesTo":["b"],"gaia:attrSpec":{"join":{"to":"c"}}}]}'::jsonb)
        = ARRAY['a', 'b', 'c']
    AND backbone.recipe_attaches_to((SELECT doc::jsonb FROM _recipes WHERE name = 'us_2014_2019_monthly_pm25_by_county_cdc')) = ARRAY['us_2019_county_tl']
    AND backbone.recipe_attaches_to((SELECT doc::jsonb FROM _recipes WHERE name = 'mdc_hospitals')) = ARRAY[]::TEXT[]);
SELECT _assert('recipe_missing_number: the first gaia:missing entry that reads as a number; NULL when none',
    backbone.recipe_missing_number('{"gaia:missing":["-9999"]}'::jsonb) = -9999
    AND backbone.recipe_missing_number('{"gaia:missing":["NA","-1.5"]}'::jsonb) = -1.5
    AND backbone.recipe_missing_number('{"gaia:missing":["NA"]}'::jsonb) IS NULL
    AND backbone.recipe_missing_number('{}'::jsonb) IS NULL);

SELECT _assert('recipe_concept_id: an Athena URI, a bare integer, and no concept',
    backbone.recipe_concept_id('{"schema:propertyID":[{"@id":"https://athena.ohdsi.org/search-terms/terms/2052499839"}]}'::jsonb) = 2052499839
    AND backbone.recipe_concept_id('{"schema:propertyID":[2052499839]}'::jsonb) = 2052499839
    AND backbone.recipe_concept_id('{"schema:propertyID":[{"@id":"https://example.org/other"}]}'::jsonb) IS NULL
    AND backbone.recipe_concept_id('{}'::jsonb) IS NULL);
SELECT _assert('recipe_data_type: raster value types map to a Postgres name, others pass through',
    backbone.recipe_data_type('float32') = 'float4' AND backbone.recipe_data_type('uint8') = 'int2'
    AND backbone.recipe_data_type('jsonb') = 'jsonb' AND backbone.recipe_data_type('varchar') = 'varchar');

-- -------------------------------------------------------------------------
-- loading the recipes through load_jsonld_file (the dispatch); the boundary set first, so the table that
-- attaches to it finds it; the mapping recipe is not loaded (see the errors)
-- -------------------------------------------------------------------------
CREATE TEMP TABLE _loaded AS
SELECT s.name, r.variables_loaded
FROM (SELECT * FROM _recipes WHERE name <> 'us_census_state_codes' ORDER BY name <> 'us_2018_county_tl', name) s,
     LATERAL backbone.load_jsonld_file(s.doc) r;

SELECT _assert('load_jsonld_file: loads the six recipes and reports their variable counts',
    (SELECT jsonb_object_agg(name, variables_loaded) FROM _loaded) = '{"mdc_2021_nlcd_land_cover": 1, "mdc_hospitals": 3,
        "synthetic_raster_annual": 1, "us_2014_2019_monthly_pm25_by_county_cdc": 7, "us_2018_county_tl": 2,
        "us_2018_county_svi_cdc": 6}'::jsonb);

SELECT _assert('data_source: id, name, version, license and the structure term are read from the recipe',
    (SELECT dataset_name = 'Miami-Dade Hospitals' AND dataset_version = '2026-10-17'
        AND license = 'https://creativecommons.org/publicdomain/mark/1.0/'
        AND backbone.datasource_structure(data_source_uuid) = 'vector'
     FROM backbone.data_source WHERE dataset_id = 'https://w3id.org/ohdsi/gaia/recipe/mdc_hospitals'));
SELECT _assert('data_source: geom_type is the geometry of a vector, Raster Dataset for a raster, the boundary set''s for an attached table, a label when the boundary set is not loaded',
    (SELECT geom_type FROM backbone.data_source WHERE dataset_id LIKE '%/mdc_hospitals') = 'point'
    AND (SELECT geom_type FROM backbone.data_source WHERE dataset_id LIKE '%/synthetic_raster_annual') = 'Raster Dataset'
    AND (SELECT geom_type FROM backbone.data_source WHERE dataset_id LIKE '%/us_2018_county_svi_cdc') = 'multipolygon'
    AND (SELECT geom_type FROM backbone.data_source WHERE dataset_id LIKE '%/us_2014_2019_monthly_pm25_by_county_cdc') = 'Table Dataset');
SELECT _assert('data_source: srid comes from the EPSG URI, else from the boundary set the table attaches to',
    (SELECT srid FROM backbone.data_source WHERE dataset_id LIKE '%/synthetic_raster_annual') = 5070
    AND (SELECT srid FROM backbone.data_source WHERE dataset_id LIKE '%/mdc_hospitals') = 4326
    AND (SELECT srid FROM backbone.data_source WHERE dataset_id LIKE '%/us_2014_2019_monthly_pm25_by_county_cdc') = 4269
    AND (SELECT srid FROM backbone.data_source WHERE dataset_id LIKE '%/us_2018_county_svi_cdc') = 4269);
SELECT _assert('data_source.etl_metadata keeps what a loader needs: label column, geomSpec, attachesTo, attrSpecs, retrieval, derivation, files',
    (SELECT etl_metadata->>'label_column' = 'name' AND etl_metadata->'retrieval'->>'gaia:method' = 'arcgis_featureserver'
            AND etl_metadata->'geom_spec'->'select' ? 'geom_source_value'
     FROM backbone.data_source WHERE dataset_id LIKE '%/mdc_hospitals')
    AND (SELECT etl_metadata->'retrieval'->>'gaia:credential' = 'CDC_APP_TOKEN' AND etl_metadata->'attaches_to' = '["us_2019_county_tl"]'::jsonb
         FROM backbone.data_source WHERE dataset_id LIKE '%/us_2014_2019_monthly_pm25_by_county_cdc')
    AND (SELECT etl_metadata->'attaches_to' = '["us_2018_county_tl"]'::jsonb
            AND etl_metadata->'attr_specs'->'E_TOTPOP'->'attr_spec'->'select' ? 'value_as_number'
            AND etl_metadata->'attr_specs'->'E_TOTPOP'->'attaches_to' = '["us_2018_county_tl"]'::jsonb
         FROM backbone.data_source WHERE dataset_id LIKE '%/us_2018_county_svi_cdc')
    AND (SELECT etl_metadata->'derivation'->>'gaia:method' = 'clip' FROM backbone.data_source WHERE dataset_id LIKE '%/mdc_2021_nlcd_land_cover')
    AND (SELECT jsonb_array_length(etl_metadata->'files') = 6 FROM backbone.data_source WHERE dataset_id LIKE '%/synthetic_raster_annual')
    AND NOT EXISTS (SELECT 1 FROM backbone.data_source WHERE etl_metadata ? 'joins_to'));

-- variable_source
SELECT _assert('variable_source: the validity is the declared one (period, static, one year)',
    (SELECT bool_and(start_date = '2014-01-01' AND end_date = '2019-12-31') FROM backbone.variable_source vs
     JOIN backbone.data_source ds USING (data_source_uuid) WHERE ds.dataset_id LIKE '%/us_2014_2019_monthly_pm25_by_county_cdc')
    AND (SELECT bool_and(start_date = '1900-01-01' AND end_date = '2100-12-31') FROM backbone.variable_source vs
         JOIN backbone.data_source ds USING (data_source_uuid) WHERE ds.dataset_id LIKE '%/mdc_hospitals')
    AND (SELECT bool_and(start_date = '2021-01-01' AND end_date = '2021-12-31') FROM backbone.variable_source vs
         JOIN backbone.data_source ds USING (data_source_uuid) WHERE ds.dataset_id LIKE '%/mdc_2021_nlcd_land_cover')
    AND (SELECT bool_and(start_date = '2018-01-01' AND end_date = '2018-12-31') FROM backbone.variable_source vs
         JOIN backbone.data_source ds USING (data_source_uuid) WHERE ds.dataset_id LIKE '%/us_2018_county_svi_cdc'));
SELECT _assert('variable_source: concept id from the Athena URI; none where the recipe gives none',
    (SELECT attr_concept_id FROM backbone.variable_source WHERE variable_name = 'pm25_annual'
        AND data_source_uuid = (SELECT data_source_uuid FROM backbone.data_source WHERE dataset_id LIKE '%/synthetic_raster_annual')) = 2052499839
    AND (SELECT attr_concept_id IS NULL FROM backbone.variable_source WHERE variable_name = 'lc'
        AND data_source_uuid = (SELECT data_source_uuid FROM backbone.data_source WHERE dataset_id LIKE '%/mdc_2021_nlcd_land_cover')));
SELECT _assert('variable_source: types and unit are read from the recipe',
    (SELECT data_type = 'float4' AND unit_code = 'http://qudt.org/vocab/unit/MicroGM-PER-M3' FROM backbone.variable_source WHERE variable_name = 'pm25_annual')
    AND (SELECT data_type = 'int2' FROM backbone.variable_source WHERE variable_name = 'lc')
    AND (SELECT data_type = 'float8' FROM backbone.variable_source WHERE variable_name = 'E_TOTPOP'));

-- attr_index: only the variables to be loaded as values
SELECT _assert('attr_index: the four PM2.5 measures are registered, the id and FIPS columns are not',
    (SELECT array_agg(variable_name::text ORDER BY variable_name) FROM backbone.attr_index WHERE table_name = 'us_2014_2019_monthly_pm25_by_county_cdc')
        = ARRAY['pm25_max_pred', 'pm25_mean_pred', 'pm25_med_pred', 'pm25_pop_pred']);
SELECT _assert('attr_index: the SVI measures are registered, the FIPS identifier is not',
    (SELECT array_agg(variable_name::text ORDER BY variable_name COLLATE "C") FROM backbone.attr_index WHERE table_name = 'us_2018_county_svi_cdc')
        = ARRAY['AREA_SQMI', 'E_HU', 'E_TOTPOP', 'M_HU', 'M_TOTPOP']);
SELECT _assert('attr_index: a numeric attribute is registered, an identifier and a name are not (the identifier-column bug)',
    (SELECT array_agg(variable_name::text) FROM backbone.attr_index WHERE table_name = 'mdc_hospitals') = ARRAY['zipcode']
    AND NOT EXISTS (SELECT 1 FROM backbone.attr_index WHERE table_name = 'us_2018_county_tl'));
SELECT _assert('attr_index: nodata comes from gaia:missing; dates and concept as declared',
    (SELECT attr_no_value_as_number = -9999 AND attr_start_date = '2014-01-01' AND attr_end_date = '2019-12-31' AND attr_concept_id = 2052499839
     FROM backbone.attr_index WHERE table_name = 'synthetic_raster_annual' AND variable_name = 'pm25_annual'));
SELECT _assert('attr_index: a categorical raster measure is registered for its year',
    (SELECT attr_start_date = '2021-01-01' AND attr_end_date = '2021-12-31' FROM backbone.attr_index WHERE table_name = 'mdc_2021_nlcd_land_cover'));
SELECT _assert('geom_index: one row per recipe table, with the data source geometry type',
    (SELECT count(*) FROM backbone.geom_index WHERE table_name IN (SELECT name FROM _loaded)) = 6
    AND (SELECT geom_type_source_value FROM backbone.geom_index WHERE table_name = 'mdc_hospitals') = 'point');

-- loading again changes nothing
SELECT count(*) AS attr_rows_before FROM backbone.attr_index \gset
SELECT count(*) AS vs_rows_before FROM backbone.variable_source \gset
SELECT count(*) FROM _recipes, LATERAL backbone.load_jsonld_file(doc) WHERE name <> 'us_census_state_codes' \gset
SELECT _assert('loading the recipes a second time adds no rows',
    (SELECT count(*) FROM backbone.attr_index) = :attr_rows_before AND (SELECT count(*) FROM backbone.variable_source) = :vs_rows_before);

-- -------------------------------------------------------------------------
-- validity is optional: none declared gives the static period, never an inferred one
-- -------------------------------------------------------------------------
SELECT count(*) FROM backbone.load_jsonld_file((SELECT (doc::jsonb - 'gaia:validity')::text FROM _recipes WHERE name = 'mdc_2021_nlcd_land_cover')) \gset
SELECT _assert('a recipe without gaia:validity is registered for the static period',
    (SELECT start_date = '1900-01-01' AND end_date = '2100-12-31' FROM backbone.variable_source vs
     JOIN backbone.data_source ds USING (data_source_uuid) WHERE ds.dataset_id LIKE '%/mdc_2021_nlcd_land_cover' AND vs.variable_name = 'lc'));

-- -------------------------------------------------------------------------
-- errors
-- -------------------------------------------------------------------------
SELECT _assert('a recipe whose gaia:validity cannot be read is refused',
    _raises($q$SELECT backbone.ingest_recipe_metadata((SELECT jsonb_set(doc::jsonb, '{gaia:validity}', '{"gaia:start":"soon","gaia:end":"later"}') FROM _recipes WHERE name = 'mdc_hospitals'))$q$, 'cannot be read'));
SELECT _assert('a recipe whose @id does not end with its table id is refused',
    _raises($q$SELECT backbone.ingest_recipe_metadata((SELECT jsonb_set(doc::jsonb, '{@id}', '"https://w3id.org/ohdsi/gaia/recipe/other"') FROM _recipes WHERE name = 'mdc_hospitals'))$q$, 'must end with the table id'));
SELECT _assert('a document that is not a recipe is refused by ingest_recipe_metadata',
    _raises($q$SELECT backbone.ingest_recipe_metadata('{"@id":"https://x/y","name":"y"}'::jsonb)$q$, 'not a recipe'));
SELECT _assert('a recipe with an unknown representation is refused',
    _raises($q$SELECT backbone.ingest_recipe_metadata((SELECT jsonb_set(doc::jsonb, '{gaia:representation}', '"cube"') FROM _recipes WHERE name = 'mdc_hospitals'))$q$, 'gaia:representation'));
SELECT _assert('a mapping (crosswalk) recipe is refused with a message, not loaded',
    _raises($q$SELECT * FROM backbone.load_jsonld_file((SELECT doc FROM _recipes WHERE name = 'us_census_state_codes'))$q$, 'mapping (crosswalk) recipe'));
SELECT _assert('a recipe of another profile is refused by load_jsonld_file, not read as a flat document',
    _raises($q$SELECT * FROM backbone.load_jsonld_file((SELECT jsonb_set(doc::jsonb, '{schema:subjectOf,dcterms:conformsTo}', '[{"@id":"https://w3id.org/ohdsi/gaia/recipe/0.2"}]')::text FROM _recipes WHERE name = 'mdc_hospitals'))$q$,
            'declares recipe profile https://w3id.org/ohdsi/gaia/recipe/0.2'));

ROLLBACK;
