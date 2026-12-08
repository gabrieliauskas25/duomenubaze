DROP VIEW IF EXISTS v_rezervacijos CASCADE;
DROP FUNCTION IF EXISTS vietu_busenos(BIGINT, DATE, TIME, TIME) CASCADE;
DROP FUNCTION IF EXISTS uzbaigti_pasibaigusias() CASCADE;
DROP TABLE IF EXISTS mokejimai CASCADE;
DROP TABLE IF EXISTS rezervacijos CASCADE;
DROP TABLE IF EXISTS vietos CASCADE;
DROP TABLE IF EXISTS aiksteles CASCADE;
DROP TABLE IF EXISTS vartotojai CASCADE;
DROP TYPE IF EXISTS vartotojo_role CASCADE;
DROP TYPE IF EXISTS rezervacijos_busena CASCADE;
DROP TYPE IF EXISTS mokejimo_busena CASCADE;

CREATE EXTENSION IF NOT EXISTS btree_gist;
CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TYPE vartotojo_role AS ENUM ('vartotojas', 'administratorius');
CREATE TYPE rezervacijos_busena AS ENUM ('aktyvi', 'atsaukta', 'baigta');
CREATE TYPE mokejimo_busena AS ENUM ('laukiama', 'apmoketa');

CREATE TABLE vartotojai (
id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
vardas VARCHAR(50) NOT NULL,
pavarde VARCHAR(50) NOT NULL,
el_pastas VARCHAR(254) NOT NULL,
slaptazodzio_hash TEXT NOT NULL,
role vartotojo_role NOT NULL DEFAULT 'vartotojas',
sukurta TIMESTAMPTZ NOT NULL DEFAULT now(),
CONSTRAINT vartotojai_el_pasto_domenas CHECK (el_pastas ~* '^[^@\s]+@(stud\.)?vilniustech\.lt$')
);

CREATE UNIQUE INDEX vartotojai_el_pastas_uq ON vartotojai (lower(el_pastas));

CREATE TABLE aiksteles (
id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
pavadinimas VARCHAR(100) NOT NULL UNIQUE,
adresas VARCHAR(200),
kaina_eur NUMERIC(6, 2) NOT NULL DEFAULT 2.00,
CONSTRAINT aiksteles_kaina_teigiama CHECK (kaina_eur >= 0)
);

CREATE TABLE vietos (
id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
aikstele_id BIGINT NOT NULL REFERENCES aiksteles (id) ON DELETE RESTRICT,
numeris VARCHAR(10) NOT NULL,
CONSTRAINT vietos_numeris_uq UNIQUE (aikstele_id, numeris),
CONSTRAINT vietos_numeris_formatas CHECK (numeris ~ '^[A-Z]{1,2}[0-9]{1,3}$')
);

CREATE TABLE rezervacijos (
id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
vartotojas_id BIGINT NOT NULL REFERENCES vartotojai (id) ON DELETE CASCADE,
vieta_id BIGINT NOT NULL REFERENCES vietos (id) ON DELETE CASCADE,
data DATE NOT NULL,
pradzia TIME NOT NULL,
pabaiga TIME NOT NULL,
busena rezervacijos_busena NOT NULL DEFAULT 'aktyvi',
sukurta TIMESTAMPTZ NOT NULL DEFAULT now(),
atsaukta_kada TIMESTAMPTZ,
laikotarpis TSRANGE GENERATED ALWAYS AS (tsrange(data + pradzia, data + pabaiga, '[)')) STORED,
CONSTRAINT rezervacijos_laikas_teisingas CHECK (pabaiga > pradzia),
CONSTRAINT rezervacijos_atsaukimo_laikas CHECK ((busena = 'atsaukta') = (atsaukta_kada IS NOT NULL)),
CONSTRAINT rezervacijos_nepersidengia EXCLUDE USING gist (vieta_id WITH =, laikotarpis WITH &&) WHERE (busena = 'aktyvi')
);

CREATE UNIQUE INDEX rezervacijos_viena_aktyvi_uq ON rezervacijos (vartotojas_id) WHERE busena = 'aktyvi';
CREATE INDEX rezervacijos_data_idx ON rezervacijos (data);

CREATE TABLE mokejimai (
id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
rezervacija_id BIGINT NOT NULL UNIQUE REFERENCES rezervacijos (id) ON DELETE CASCADE,
suma NUMERIC(6, 2) NOT NULL,
busena mokejimo_busena NOT NULL DEFAULT 'laukiama',
sukurta TIMESTAMPTZ NOT NULL DEFAULT now(),
apmoketa_kada TIMESTAMPTZ,
CONSTRAINT mokejimai_suma_teigiama CHECK (suma >= 0),
CONSTRAINT mokejimai_apmokejimo_laikas CHECK ((busena = 'apmoketa') = (apmoketa_kada IS NOT NULL))
);

CREATE VIEW v_rezervacijos AS
SELECT r.id AS rezervacijos_id, u.id AS vartotojo_id, u.vardas || ' ' || u.pavarde AS vartotojas, u.el_pastas, a.pavadinimas AS aikstele, v.numeris AS vieta, r.data, r.pradzia, r.pabaiga, r.busena AS rezervacijos_busena, m.busena AS mokejimo_busena, m.suma, r.sukurta
FROM rezervacijos r
JOIN vartotojai u ON u.id = r.vartotojas_id
JOIN vietos v ON v.id = r.vieta_id
JOIN aiksteles a ON a.id = v.aikstele_id
LEFT JOIN mokejimai m ON m.rezervacija_id = r.id;

CREATE FUNCTION vietu_busenos(p_aikstele BIGINT, p_data DATE, p_nuo TIME, p_iki TIME)
RETURNS TABLE (vietos_id BIGINT, numeris VARCHAR, laisva BOOLEAN)
LANGUAGE sql STABLE AS $$
SELECT v.id, v.numeris, NOT EXISTS (
SELECT 1 FROM rezervacijos r
WHERE r.vieta_id = v.id AND r.busena = 'aktyvi'
AND r.laikotarpis && tsrange(p_data + p_nuo, p_data + p_iki, '[)')
)
FROM vietos v
WHERE v.aikstele_id = p_aikstele
ORDER BY substring(v.numeris FROM '^[A-Z]+'), substring(v.numeris FROM '[0-9]+$')::INT;
$$;

CREATE FUNCTION uzbaigti_pasibaigusias()
RETURNS INTEGER
LANGUAGE sql AS $$
WITH atnaujinta AS (
UPDATE rezervacijos SET busena = 'baigta'
WHERE busena = 'aktyvi' AND upper(laikotarpis) <= localtimestamp
RETURNING 1
)
SELECT count(*)::INT FROM atnaujinta;
$$;