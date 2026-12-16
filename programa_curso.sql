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

-----------------------
-- tabela temporaria --
-----------------------

CREATE TABLE IF NOT EXISTS public.t_programa_curso AS
    SELECT DISTINCT
        public.f_tratar_texto(programa_curso) AS programa_curso
    FROM
        public.ufpe_producao_academica_pre_processamento
    WHERE
        programa_curso IS NOT NULL AND public.f_tratar_texto(nivel_academico) = 'GRADUACAO' -- testes aplicados em graduação por enquanto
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