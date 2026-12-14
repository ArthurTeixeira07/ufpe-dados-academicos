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

-------------------------
-- tratamento de dados --
-------------------------

-- normalizar texto --
CREATE OR REPLACE FUNCTION public.f_tratar_texto (coluna character varying)
    RETURNS character varying LANGUAGE 'plpgsql' AS
$$
DECLARE
    v_texto character varying;
    v_palavras character varying[];
BEGIN
    v_texto := regexp_replace(UPPER(unaccent(coluna)), '[^A-Z0-9-]', ' ', 'g');
    v_palavras := regexp_split_to_array(v_texto, '\s+');
    v_texto := TRIM(array_to_string(v_palavras[1:CARDINALITY(v_palavras)], ' '));

    RETURN NULLIF(v_texto, '');
END;
$$;

-- transformar dados de texto em inteiro --
CREATE OR REPLACE FUNCTION public.f_texto_para_inteiro (coluna character varying)
    RETURNS integer LANGUAGE 'plpgsql' AS
$$
BEGIN
    RETURN NULLIF(
        TRIM(coluna), ''
    )::integer;
END;
$$;

-- separar 2 textos a partir de um separador --
CREATE OR REPLACE FUNCTION public.f_separar_texto (
    coluna character varying,
    delimitador character varying,
    posicao integer
)
    RETURNS character varying LANGUAGE 'plpgsql' AS
$$
BEGIN
    RETURN TRIM(SPLIT_PART(coluna, delimitador, posicao));
END;
$$;

-- transformar sigla do centro em nome por extenso --
CREATE OR REPLACE FUNCTION public.f_tratar_centro (coluna character varying)
    RETURNS character varying LANGUAGE 'plpgsql' AS
$$
DECLARE
    v_centro character varying;
BEGIN
    v_centro := public.f_separar_texto(public.f_tratar_texto(coluna), '-', 2);

    RETURN CASE
        WHEN v_centro LIKE '%CAC%'  THEN 'CENTRO DE ARTES E COMUNICACAO'
        WHEN v_centro LIKE '%CAV%'  THEN 'CENTRO ACADEMICO DE VITORIA'
        WHEN v_centro LIKE '%CAS%'  THEN 'CENTRO ACADEMICO DO SERTAO'
        WHEN v_centro LIKE '%CAA%'  THEN 'CENTRO ACADEMICO DO AGRESTE'
        WHEN v_centro LIKE '%CA%'   THEN 'CENTRO ACADEMICO DO AGRESTE'
        WHEN v_centro LIKE '%CB%'    THEN 'CENTRO DE BIOCIENCIAS'
        WHEN v_centro LIKE '%CCSA%' THEN 'CENTRO DE CIENCIAS SOCIAIS APLICADAS'
        WHEN v_centro LIKE '%CCS%'  THEN 'CENTRO DE CIENCIAS DA SAUDE'
        WHEN v_centro LIKE '%CCJ%'  THEN 'CENTRO DE CIENCIAS JURIDICAS'
        WHEN v_centro LIKE '%CCM%'  THEN 'CENTRO DE CIENCIAS MEDICAS'
        WHEN v_centro LIKE '%CCEN%' THEN 'CENTRO DE CIENCIAS EXATAS E DA NATUREZA'
        WHEN v_centro LIKE '%CE%'   THEN 'CENTRO DE EDUCACAO'
        WHEN v_centro LIKE '%CFCH%' THEN 'CENTRO DE FILOSOFIA E CIENCIAS HUMANAS'
        WHEN v_centro LIKE '%CTG%'  THEN 'CENTRO DE TECNOLOGIA E GEOCIENCIAS'
        WHEN v_centro LIKE '%CIN%'  THEN 'CENTRO DE INFORMATICA'
        ELSE NULL
    END AS v_centro;
END;
$$;

-- tratar coluna de turnos --
CREATE OR REPLACE FUNCTION public.f_tratar_turnos (coluna character varying)
    RETURNS character varying[] LANGUAGE 'plpgsql' AS
$$
DECLARE
    v_turnos character varying;
BEGIN
    v_turnos := public.f_tratar_texto(coluna);

    IF v_turnos = 'TURNO INDEFINIDO' THEN
        RETURN NULL;
    END IF;

    RETURN regexp_split_to_array(
        v_turnos,
        '\s+OU\s+'
    );
END;
$$;

-------------------------------------
-- inserir dados na tabela destino --
-------------------------------------

INSERT INTO public.ufpe_graduacao (
 -- id -> gerado automaticamente
    cd_curso,
    cd_inep,
    curso,
    nivel,
    cd_coordenacao,
    coordenacao,
    centro,
    tipo_oferta,
    modalidade,
    cd_area_cnpq,
    area_cnpq,
    turnos,
    carga_horaria_min_obrigatorias,
    carga_horaria_min_eletivas
)
SELECT
    public.f_texto_para_inteiro(cd_curso),
    public.f_texto_para_inteiro(cd_inep),
    public.f_tratar_texto(curso),
    public.f_tratar_texto(nivel),
    public.f_texto_para_inteiro(cd_unidade_responsavel),
    public.f_separar_texto(unidade_responsavel, '-', 1),
    public.f_tratar_centro(unidade_responsavel),
    public.f_tratar_texto(tipo_oferta),
    public.f_tratar_texto(modalidade),
    public.f_texto_para_inteiro(cd_area_cnpq),
    public.f_tratar_texto(area_cnpq),
    public.f_tratar_turnos(turnos),
    public.f_texto_para_inteiro(carga_horaria_min_obrigatorias),
    public.f_texto_para_inteiro(carga_horaria_min_eletivas)
FROM
    public.ufpe_graduacao_pre_processamento
WHERE
    etiqueta = (
        SELECT MAX(etiqueta) FROM public.ufpe_graduacao_pre_processamento
    );

---------------------------------------------------------------
-- apagando procedimentos e funções utilizadas no tratamento --
---------------------------------------------------------------

-- procedimentos --
DROP PROCEDURE IF EXISTS
    public.p_definir_storage(coluna character varying);

-- funções --
DROP FUNCTION IF EXISTS
    public.f_tratar_texto(coluna character varying),
    public.f_texto_para_inteiro(coluna character varying),
    public.f_separar_texto(
        coluna character varying,
        delimitador character varying,
        posicao integer
    ),
    public.f_tratar_centro(coluna character varying),
    public.f_tratar_turnos(coluna character varying);

END;
$main$;