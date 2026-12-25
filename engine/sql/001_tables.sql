-- Lo que se guarda. Los CSV de data/ son la fuente; esta base se rehace desde ellos en cada corrida.

CREATE TABLE province (
    code   VARCHAR PRIMARY KEY,
    name   VARCHAR NOT NULL,
    region VARCHAR NOT NULL CHECK (region IN ('costa', 'sierra', 'amazonia', 'insular'))
);

-- Una gaceta leída. Las que solo se conocen por su total no tienen huella del archivo.
CREATE TABLE bulletin (
    year          INTEGER NOT NULL,
    week          INTEGER NOT NULL CHECK (week BETWEEN 1 AND 53),
    cutoff        DATE,
    cases         INTEGER NOT NULL,
    deaths        INTEGER,
    checks_passed INTEGER,
    checks_total  INTEGER,
    url           VARCHAR NOT NULL,
    sha256        VARCHAR,
    PRIMARY KEY (year, week)
);

-- Casos por semana según la última gaceta. El código 00 es el país.
CREATE TABLE weekly_case (
    code  VARCHAR NOT NULL,
    year  INTEGER NOT NULL,
    week  INTEGER NOT NULL CHECK (week BETWEEN 1 AND 53),
    cases INTEGER NOT NULL CHECK (cases >= 0),
    PRIMARY KEY (code, year, week)
);

-- Los mismos casos según la base de vigilancia del Ministerio, que OBSALUD obtuvo con un pedido de
-- información pública (doi.org/10.5281/zenodo.24751583, CC BY 4.0). Llega a la semana 36 de 2025.
CREATE TABLE registry_case (
    code  VARCHAR NOT NULL,
    year  INTEGER NOT NULL,
    week  INTEGER NOT NULL CHECK (week BETWEEN 1 AND 53),
    cases INTEGER NOT NULL CHECK (cases >= 0),
    PRIMARY KEY (code, year, week)
);

-- Cada número que apareció o cambió, y la gaceta que lo trajo. Las 13 últimas semanas de cada gaceta
-- están siempre, cambien o no: con ellas se mide el atraso con que se reporta.
CREATE TABLE revision (
    bulletin_year INTEGER NOT NULL,
    bulletin_week INTEGER NOT NULL,
    code          VARCHAR NOT NULL,
    year          INTEGER NOT NULL,
    week          INTEGER NOT NULL,
    cases         INTEGER NOT NULL,
    PRIMARY KEY (bulletin_year, bulletin_week, code, year, week)
);

-- La tabla de la gaceta: total del año por provincia y cuántos fueron de cuidado.
CREATE TABLE province_total (
    code    VARCHAR NOT NULL REFERENCES province (code),
    year    INTEGER NOT NULL,
    week    INTEGER NOT NULL,
    cases   INTEGER NOT NULL,
    warning INTEGER NOT NULL,
    severe  INTEGER NOT NULL,
    rate    DECIMAL(9, 2) NOT NULL,
    PRIMARY KEY (code, year, week)
);

-- Casos semanales del país desde 2014, de OpenDengue. La gaceta empieza en 2021.
CREATE TABLE national_history (
    starts DATE PRIMARY KEY,
    cases  INTEGER NOT NULL
);

CREATE TABLE forecast (
    made_year   INTEGER NOT NULL,
    made_week   INTEGER NOT NULL,
    code        VARCHAR NOT NULL,
    year        INTEGER NOT NULL,
    week        INTEGER NOT NULL,
    low90       INTEGER NOT NULL,
    low50       INTEGER NOT NULL,
    central     INTEGER NOT NULL,
    high50      INTEGER NOT NULL,
    high90      INTEGER NOT NULL,
    PRIMARY KEY (made_year, made_week, code, year, week)
);

-- Resultado del examen del cálculo, por distancia en semanas.
CREATE TABLE exam (
    made_year    INTEGER NOT NULL,
    made_week    INTEGER NOT NULL,
    horizon      INTEGER NOT NULL,
    predictions  INTEGER NOT NULL,
    score        DOUBLE NOT NULL,
    simple_score DOUBLE NOT NULL,
    simple_name  VARCHAR NOT NULL,
    gain         DOUBLE NOT NULL,
    gain_low     DOUBLE NOT NULL,
    gain_high    DOUBLE NOT NULL,
    inside50     DOUBLE NOT NULL,
    inside90     DOUBLE NOT NULL,
    PRIMARY KEY (made_year, made_week, horizon)
);

-- El mismo examen por provincia, con todas las distancias juntas. Donde no hay ventaja no hay pronóstico.
CREATE TABLE exam_province (
    made_year   INTEGER NOT NULL,
    made_week   INTEGER NOT NULL,
    code        VARCHAR NOT NULL REFERENCES province (code),
    predictions INTEGER NOT NULL,
    gain        DOUBLE NOT NULL,
    PRIMARY KEY (made_year, made_week, code)
);

-- El atraso: por cuánto se multiplica cada una de las últimas semanas para llegar a lo que tendrá al final.
CREATE TABLE delay (
    made_year INTEGER NOT NULL,
    made_week INTEGER NOT NULL,
    weeks_ago INTEGER NOT NULL,
    factor    DOUBLE NOT NULL,
    PRIMARY KEY (made_year, made_week, weeks_ago)
);

-- El examen de campo: predecir con lo que decía cada gaceta el día que salió.
CREATE TABLE field_exam (
    made_year    INTEGER NOT NULL,
    made_week    INTEGER NOT NULL,
    horizon      INTEGER NOT NULL,
    bulletins    INTEGER NOT NULL,
    predictions  INTEGER NOT NULL,
    score        DOUBLE NOT NULL,
    simple_score DOUBLE NOT NULL,
    inside50     DOUBLE NOT NULL,
    inside90     DOUBLE NOT NULL,
    PRIMARY KEY (made_year, made_week, horizon)
);
