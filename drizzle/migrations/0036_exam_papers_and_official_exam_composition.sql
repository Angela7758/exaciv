-- Examens blancs : composition officielle et questions réservées aux examens.
--
-- 1. Les questions dont l'ID commence par « paper- » sont réservées aux examens blancs
--    fixes (tests configurés, sélection « fixed »). Elles n'apparaissent jamais dans
--    l'entraînement, les leçons, les révisions par règles ni la simulation aléatoire.
-- 2. La simulation aléatoire de 40 questions suit la répartition de l'arrêté du
--    10 octobre 2025 (article 3) : 11 / 6 / 11 / 8 / 4, tirées au hasard dans chaque thème.
-- 3. Les sessions d'un examen blanc fixe (test_id renseigné) ne dépendent plus de la
--    couverture du catalogue d'entraînement.
--
-- Chaque remplacement de texte est vérifié : si une définition attendue n'est pas trouvée,
-- la migration échoue au lieu de s'appliquer partiellement.

ALTER TABLE public.learning_questions ADD COLUMN IF NOT EXISTS exam_only boolean GENERATED ALWAYS AS (id LIKE 'paper-%') STORED;
COMMENT ON COLUMN public.learning_questions.exam_only IS 'Question réservée aux examens blancs fixes (ID préfixé « paper- »).';

DO $$
DECLARE d text; n text;
BEGIN
 -- Simulation aléatoire et entraînement général.
 SELECT pg_get_functiondef('public.start_learning_session(text,text,integer)'::regprocedure) INTO d;
 n:=replace(d,'PARTITION BY exam_theme ORDER BY position) rn FROM public.learning_questions WHERE published AND p=ANY(pathways)','PARTITION BY exam_theme ORDER BY random()) rn FROM public.learning_questions WHERE published AND NOT exam_only AND p=ANY(pathways)');
 IF n=d THEN RAISE EXCEPTION 'Migration annulée : sélection de la simulation introuvable dans start_learning_session.'; END IF; d:=n;
 n:=replace(d,') q WHERE rn<=8;',') q WHERE rn<=CASE q.exam_theme WHEN ''Principes et valeurs de la République française'' THEN 11 WHEN ''Système institutionnel et politique'' THEN 6 WHEN ''Droits et devoirs'' THEN 11 WHEN ''Histoire, géographie et culture'' THEN 8 ELSE 4 END;');
 IF n=d THEN RAISE EXCEPTION 'Migration annulée : quota de 8 questions introuvable dans start_learning_session.'; END IF; d:=n;
 n:=replace(d,'FROM public.learning_questions WHERE published AND p=ANY(pathways) AND (p_kind<>''lesson''','FROM public.learning_questions WHERE published AND NOT exam_only AND p=ANY(pathways) AND (p_kind<>''lesson''');
 IF n=d THEN RAISE EXCEPTION 'Migration annulée : sélection d''entraînement introuvable dans start_learning_session.'; END IF;
 EXECUTE n;

 -- Entraînement classé (5, 10 ou 20 questions) : comptage et sélection.
 SELECT pg_get_functiondef('public.start_classified_practice(integer,text,text,text,boolean)'::regprocedure) INTO d;
 n:=replace(d,'FROM public.learning_questions WHERE published AND path=ANY(pathways)','FROM public.learning_questions WHERE published AND NOT exam_only AND path=ANY(pathways)');
 IF n=d THEN RAISE EXCEPTION 'Migration annulée : sélection introuvable dans start_classified_practice.'; END IF;
 EXECUTE n;

 -- Tests configurés : les questions réservées ne sont utilisables qu'en sélection fixe.
 SELECT pg_get_functiondef('public.start_configured_test(uuid)'::regprocedure) INTO d;
 n:=replace(d,'FROM public.learning_questions l WHERE published AND path=ANY(pathways)','FROM public.learning_questions l WHERE published AND (NOT l.exam_only OR t.selection=''fixed'') AND path=ANY(pathways)');
 IF n=d THEN RAISE EXCEPTION 'Migration annulée : sélection introuvable dans start_configured_test.'; END IF;
 EXECUTE n;
END $$;

-- Garde de la simulation aléatoire : quotas officiels, hors questions réservées ; les examens blancs fixes sont exclus.
CREATE OR REPLACE FUNCTION public.guard_session_configuration() RETURNS trigger LANGUAGE plpgsql SET search_path=public AS $$ BEGIN IF NEW.kind='exam' AND NEW.total=40 AND NEW.test_id IS NULL AND EXISTS(SELECT 1 FROM (VALUES ('Principes et valeurs de la République française',11),('Système institutionnel et politique',6),('Droits et devoirs',11),('Histoire, géographie et culture',8),('Vivre dans la société française',4)) t(theme,needed) WHERE (SELECT count(*) FROM public.learning_questions q WHERE q.published AND NOT q.exam_only AND NEW.parcours=ANY(q.pathways) AND public.civic_topic(coalesce(q.exam_theme,q.theme))=t.theme)<t.needed) THEN RAISE EXCEPTION 'Simulation complète indisponible : il faut au moins 11, 6, 11, 8 et 4 questions publiées dans les cinq thèmes pour votre parcours. Les exercices thématiques restent disponibles.'; END IF; RETURN NEW; END $$;

-- Les questions d'examen blanc ne sont jamais lisibles directement par les clients (catalogue public, entraînement) :
-- elles ne sont servies que dans les sessions d'examen blanc, par les fonctions sécurisées.
ALTER POLICY "Published questions" ON public.learning_questions USING (published AND NOT exam_only);
