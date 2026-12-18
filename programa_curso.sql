--------------------------------------------------
-- tratamento coluna programa_curso (prototipo) --
--------------------------------------------------

DO $main$
BEGIN

---------------
-- extensões --
---------------

CREATE EXTENSION IF NOT EXISTS unaccent;
CREATE EXTENSION IF NOT EXISTS pg_trgm;

-------------
-- funções --
-------------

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

-- remover palavras desnecessarias para a similaridade --
CREATE OR REPLACE FUNCTION public.f_tratar_programa_curso (coluna character varying)
    RETURNS character varying LANGUAGE 'plpgsql' AS
$$
DECLARE
    v_programa_curso character varying;
BEGIN
    v_programa_curso := public.f_tratar_texto(coluna);

    -- remover centro
    v_programa_curso := regexp_replace(
        v_programa_curso,
        '^(CAA|CAC|CAV|CB|CCEN|CCJ|CCSA|CCS|CE|CFCH|CIN|CTG|REC)\s*-?\s*',
        ' ',
        'g'
    );

    -- remover '-' soltos
    v_programa_curso := regexp_replace(
        v_programa_curso,
        '[-]+',
        ' ',
        'g'
    );

    -- remover palavras estruturais
    v_programa_curso := regexp_replace(
        v_programa_curso,
        '\m(CURSO DE|GRADUACAO EM|POS-GRADUACAO|LATO SENSU|A DISTANCIA|PRESENCIAL|EAD|EM|DE|E|-)\M',
        ' ',
        'g'
    );

    -- remove espaços extras
    v_programa_curso := TRIM(regexp_replace(
        v_programa_curso,
        '\s+',
        ' ',
        'g'
    ));

    RETURN NULLIF(v_programa_curso, '');
END;
$$;

-----------------------
-- tabela temporaria --
-----------------------

CREATE TABLE IF NOT EXISTS public.t_programa_curso AS
    SELECT DISTINCT
        public.f_tratar_programa_curso(programa_curso) AS programa_curso
    FROM
        public.ufpe_producao_academica_pre_processamento
    WHERE
        programa_curso IS NOT NULL AND public.f_tratar_texto(nivel_academico) = 'GRADUACAO'
    ORDER BY
        programa_curso ASC;

----------------------------
-- busca por similaridade --
----------------------------

DO
$$
DECLARE
    v_programa_curso RECORD;
    v_curso RECORD;
BEGIN
    FOR v_programa_curso IN
        SELECT * FROM public.t_programa_curso
    LOOP
        SELECT
            curso,
            v_programa_curso.programa_curso,
            similarity(curso, v_programa_curso.programa_curso) AS similaridade
        INTO
            v_curso
        FROM
            public.ufpe_graduacao
        ORDER BY
        similaridade DESC
        LIMIT 1;

        RAISE NOTICE 'programa_curso: % | graduação: %',
        v_programa_curso.programa_curso,
        v_curso.curso;
    END LOOP;
END;
$$;

END;
$main$;