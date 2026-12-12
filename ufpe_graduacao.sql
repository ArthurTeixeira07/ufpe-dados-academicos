----------------------------------------
-- tratamento de dados ufpe_graduacao --
----------------------------------------

DO $main$
BEGIN

---------------
-- extensões --
---------------

CREATE EXTENSION IF NOT EXISTS unaccent;

--------------------
-- tabela destino --
--------------------

CREATE TABLE IF NOT EXISTS public.ufpe_graduacao (
    id integer GENERATED ALWAYS AS IDENTITY,
    cd_curso integer NOT NULL UNIQUE CHECK(cd_curso >= 0),
    cd_inep integer CHECK(cd_inep >= 0),
    curso character varying(50) NOT NULL,
    nivel character varying(15) NOT NULL,
    cd_coordenacao integer NOT NULL CHECK(cd_coordenacao >= 0),
    coordenacao character varying(100),
    centro character varying(50) NOT NULL,
    tipo_oferta character varying(15) NOT NULL,
    modalidade character varying(15) NOT NULL,
    cd_area_cnpq integer CHECK(cd_area_cnpq >= 0),
    area_cnpq character varying(100),
    turnos character varying[] NOT NULL,
    carga_horaria_min_obrigatorias integer NOT NULL CHECK(carga_horaria_min_obrigatorias >= 0),
    carga_horaria_min_eletivas integer NOT NULL CHECK(carga_horaria_min_eletivas >= 0),
    CONSTRAINT pk_ufpe_graduacao PRIMARY KEY(id),
    CONSTRAINT ck_nivel CHECK (
        nivel IN (
            'BACHARELADO',
            'LICENCIATURA'
        )
    ),
    CONSTRAINT ck_tipo_oferta CHECK (
        tipo_oferta IN (
            'ANUAL',
            'TEMPORARIO',
            'SEMESTRAL',
            'REGULAR'
        )
    ),
    CONSTRAINT ck_modalidade CHECK (
        turnos <@ ARRAY [
            'MATUTINO',
            'VESPERTINO',
            'NOTURNO',
            'MATUTINO E VESPERTINO',
            'VESPERTINO E NOTURNO'
        ]::character varying[]
    )
);

-------------------------------------------------
-- storage main para colunas character varying --
-------------------------------------------------

CREATE OR REPLACE PROCEDURE public.p_definir_storage (coluna character varying)
    LANGUAGE 'plpgsql' AS
$$
BEGIN
    EXECUTE FORMAT(
        'ALTER TABLE public.ufpe_graduacao
         ALTER COLUMN %I SET STORAGE MAIN;',
         coluna
    );
END;
$$;

-- alterando colunas --
CALL public.p_definir_storage('curso');
CALL public.p_definir_storage('nivel');
CALL public.p_definir_storage('coordenacao');
CALL public.p_definir_storage('centro');
CALL public.p_definir_storage('tipo_oferta');
CALL public.p_definir_storage('modalidade');
CALL public.p_definir_storage('area_cnpq');
CALL public.p_definir_storage('turnos');