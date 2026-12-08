INSERT INTO vartotojai (vardas, pavarde, el_pastas, slaptazodzio_hash, role) VALUES
('Admin', 'Adminas', 'admin@vilniustech.lt', crypt('Slaptazodis123', gen_salt('bf', 10)), 'administratorius'),
('Jonas', 'Jonaitis', 'jonas.jonaitis@stud.vilniustech.lt', crypt('Slaptazodis123', gen_salt('bf', 10)), 'vartotojas'),
('Ona', 'Onaitė', 'ona.onaite@stud.vilniustech.lt', crypt('Slaptazodis123', gen_salt('bf', 10)), 'vartotojas'),
('Petras', 'Petraitis', 'petras.petraitis@stud.vilniustech.lt', crypt('Slaptazodis123', gen_salt('bf', 10)), 'vartotojas'),
('Rūta', 'Rūtaitė', 'ruta.rutaite@vilniustech.lt', crypt('Slaptazodis123', gen_salt('bf', 10)), 'vartotojas');

INSERT INTO aiksteles (pavadinimas, adresas, kaina_eur) VALUES
('Aikštelė A', 'Saulėtekio al. 11', 2.00),
('Aikštelė B', 'Saulėtekio al. 15', 2.00);

INSERT INTO vietos (aikstele_id, numeris)
SELECT a.id, 'A' || n FROM aiksteles a, generate_series(1, 12) AS n WHERE a.pavadinimas = 'Aikštelė A';

INSERT INTO vietos (aikstele_id, numeris)
SELECT a.id, 'B' || n FROM aiksteles a, generate_series(1, 8) AS n WHERE a.pavadinimas = 'Aikštelė B';

INSERT INTO rezervacijos (vartotojas_id, vieta_id, data, pradzia, pabaiga)
SELECT (SELECT id FROM vartotojai WHERE el_pastas LIKE 'jonas%'), (SELECT id FROM vietos WHERE numeris = 'A3'), CURRENT_DATE + 1, '08:00', '17:00';

INSERT INTO rezervacijos (vartotojas_id, vieta_id, data, pradzia, pabaiga)
SELECT (SELECT id FROM vartotojai WHERE el_pastas LIKE 'ona%'), (SELECT id FROM vietos WHERE numeris = 'A5'), CURRENT_DATE + 1, '09:00', '13:00';

INSERT INTO rezervacijos (vartotojas_id, vieta_id, data, pradzia, pabaiga)
SELECT (SELECT id FROM vartotojai WHERE el_pastas LIKE 'petras%'), (SELECT id FROM vietos WHERE numeris = 'A3'), CURRENT_DATE + 2, '10:00', '15:00';

INSERT INTO rezervacijos (vartotojas_id, vieta_id, data, pradzia, pabaiga, busena)
SELECT (SELECT id FROM vartotojai WHERE el_pastas LIKE 'ruta%'), (SELECT id FROM vietos WHERE numeris = 'B2'), CURRENT_DATE - 3, '08:00', '16:00', 'baigta';

INSERT INTO mokejimai (rezervacija_id, suma, busena, apmoketa_kada)
SELECT r.id, a.kaina_eur,
CASE WHEN u.el_pastas LIKE 'ona%' THEN 'laukiama' ELSE 'apmoketa' END::mokejimo_busena,
CASE WHEN u.el_pastas LIKE 'ona%' THEN NULL ELSE r.sukurta END
FROM rezervacijos r
JOIN vartotojai u ON u.id = r.vartotojas_id
JOIN vietos v ON v.id = r.vieta_id
JOIN aiksteles a ON a.id = v.aikstele_id;