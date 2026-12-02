# Backlog

Tout ce qui dépasse le jalon en cours est noté ici au lieu d'être fait (règle du projet). Une ligne = une tâche, avec son origine et le jalon où elle sera reprise.

| ID | Tâche | Origine | Reprise en |
|---|---|---|---|
| B01 | Exporter le modèle de menace au format JSON d'OWASP Threat Dragon (diagramme de flux dessiné dans l'outil) et le versionner à côté de `docs/threat-model.md` | J0 : le modèle v1 est en Markdown avec diagramme Mermaid ; l'export Threat Dragon n'a pas pu être validé dans l'outil depuis cet environnement | Avant J4 (premier connecteur Microsoft 365) |
| B02 | Activer CodeQL : le workflow est prêt, il suffit que le fondateur ajoute la variable de dépôt `ENABLE_CODEQL=true` (le dépôt est public, donc gratuit) | J0 | Fondateur, quand il veut |
| B03 | Analyse antivirus des pièces jointes (captures d'écran, fichiers) avant stockage durable | Modèle de menace M20 | J3 ou J7 |
| B04 | Interface : parcours clairs par rôle (ce que je vois, ce que je peux faire, ce que je ne peux pas faire) et indicateurs de valeur de production à définir avec le fondateur | Consigne du fondateur du 5 novembre 2026 | J1 (spec) puis J5 |
| B05 | Rendre vérifiable l'engagement « même l'éditeur ne lit pas vos données sans votre accord » : chiffrement applicatif par organisation du contenu des conversations (clés dans Vault), car la RLS n'empêche pas le propriétaire du projet Supabase de lire la base | Modèle de menace M30 | Avant le premier client payant |
| B06 | Au premier `package-lock.json` : ajouter npm à Dependabot, vérifier sur GitHub les étapes de dépendances (qui n'ont tourné qu'en local), trier les alertes GuardDog puis le rendre bloquant, et revoir la règle `releve-env-bulk-read` pour la configuration Vite si elle gêne | J0 : ces étapes dorment sans fichier de verrouillage | Premier jalon applicatif (J3 ou J5) |
| B08 | Chaîne de hachage du journal d'audit, ancrée hors de la base (condensat publié chaque jour dans un stockage séparé) : rend vérifiable que l'éditeur n'a pas modifié le journal. Complète B05 | J2 : l'insertion seule protège contre l'application, pas contre le propriétaire du projet | Avant le premier client payant |
| B09 | Étudier le mode d'accès d'un technicien d'ESN au tenant Microsoft 365 d'un client réel (GDAP ou compte dans le tenant) et en tirer `docs/permissions-graph.md` | Question Q1 de la spec : la base sait lier un compte Microsoft par technicien, pas encore quel type de compte il sera chez un client | Avant J4 pour le tenant de test ; avant le premier pilote réel pour les clients |
| B10 | Stocker le durcissement de classe d'une capacité par organisation (le code sait l'appliquer, `effectiveClass`, mais le schéma n'a pas de table pour le conserver) ; à ajouter avec l'écran administrateur client si un pilote en a besoin | J3.4 | J5 ou plus tard |
| B11 | Chat : réponse en flux (streaming), textes en anglais, rattachement du salarié à l'annuaire (`directory_user_id`), conversation reprise après une longue absence, calibrage du seuil de similarité de la base de connaissance | J3.5 | J5 et J6 |
| B12 | Vérifier aussi la signature du jeton Microsoft du valideur côté Relève (clés publiques du locataire) : aujourd'hui `actions` contrôle locataire, identifiant d'objet et expiration, et c'est Microsoft Graph qui refuse un jeton falsifié à l'appel. Défense en profondeur, à ajouter avec le connecteur réel | J3.7 | J4 |
| B13 | Action à issue « incertaine » : écran de revue pour le technicien (état réel du compte, puis clôture manuelle « faite » ou « non faite » avec motif, journalisée). Aujourd'hui l'action reste « incertaine » et n'est jamais rejouée toute seule | J3.7 | J5 |
| B14 | Notifier le super administrateur à la création d'un client par une ESN (histoire E3) et prévenir le valideur remplaçant et l'administrateur du client d'une délégation créée (I3) : aujourd'hui seule la trace d'audit existe, aucun canal d'envoi | J3.9 | J4 (canaux) puis J5 |
| B15 | Édition des chaînes de valideurs (`approval_policies`) par l'administrateur du client : la table et son verrou existent, aucune opération de la fonction `admin` ne les écrit ; les chaînes de la démonstration viennent de la graine | J3.9 | J5, avec l'écran « Valideurs » |
| B16 | Import des salariés par fichier (`directory_users`) et envoi des invitations par e-mail | J3.9 | J5 |
| B17 | Révocation d'une invitation en attente par celui qui l'a émise (aujourd'hui elle expire seule au bout de 7 jours) | J3.9 | J5 |
| B18 | GLPI : retrouver le demandeur dans GLPI par son e-mail (aujourd'hui le demandeur est écrit dans le corps du ticket) et renseigner la catégorie ITIL ; à faire après le contrôle de contrat sur une instance réelle | J4.1 | Après le premier essai réel |
| B19 | Contrôle de contrat GLPI sur l'instance d'essai : statuts, lien « fils de », suivi, colonnes de recherche, activation de l'API, version (10 ou 11 : l'API v2 de GLPI 11 est une alternative) | J4.1 | Au démarrage de l'essai GLPI Cloud (45 jours : pas avant) |
| B20 | Remplacer le secret client de l'application Relève par un **certificat** (assertion signée) et prévoir sa rotation : un seul secret sert à lire l'annuaire de tous les clients consentants | J4.3 | Avant le premier client payant |
| B21 | Microsoft 365 : si l'e-mail du salarié n'est pas son nom d'utilisateur (UPN), retrouver le compte par l'attribut `mail` | J4.3 | Premier pilote |
| B22 | Console : demander le jeton délégué du valideur avec la revendication `ngcmfa` (second facteur de moins de 10 minutes exigé par Microsoft depuis janvier 2026) et redemander l'authentification sur un refus 403 | J4.4 | J5 |
| B23 | Règle X2 : détecter une méthode « téléphone », « e-mail » ou « code logiciel » ajoutée récemment (Microsoft n'en donne pas la date) par les journaux d'audit « User registered security info » | J4.3 | Avant le niveau 1 chez un pilote |
| B24 | Règle X1 : voir aussi les rôles reçus par un groupe et les rôles éligibles (PIM) | J4.3 | Avant le niveau 1 chez un pilote |
| B25 | Règle « panne Microsoft 365 reconnue » (P1) : interroger l'état des services toutes les 5 minutes (la capacité de lecture existe), produire le déclencheur `m365.service_degraded` et répondre aux salariés par un gabarit | J4.7 | Si le temps le permet avant la démo |
| B26 | Envoyer les notifications de l'astreinte (table `notifications`) par e-mail ou Teams, en plus de la console | J4.7 | Avec B14 |
| B27 | Planifier la tâche `cron?job=alerts-tick` chaque minute (pg_cron et pg_net, secret des tâches dans le coffre) au premier déploiement ; sans elle, ni confirmation à l'échéance, ni regroupement, ni silence | J4.7 | Premier déploiement (guidé) |
| B28 | Délai d'anti-battement réglable par source (aujourd'hui 3 minutes ou 2 événements pour toutes) | J4.6 | Après les premiers retours du pilote |
| B29 | Un ticket copié vers GLPI APRÈS le regroupement (demande traitée plus tard) n'est pas lié au ticket parent dans GLPI : le lier à la copie, s'il appartient à un incident | J4.7 | J5 |
| B30 | Le chat ne sait pas encore dire au salarié qu'un incident est en cours AVANT que la tâche planifiée ne le rattache (jusqu'à une minute) : lire l'incident ouvert de la catégorie dans l'orchestrateur | J4.7 | J5 |
| B07 | Publier le rapport Semgrep dans l'onglet « Code scanning » de GitHub (gratuit sur un dépôt public) : demande un job séparé avec `security-events: write` pour garder les permissions minimales | J0 | Avant J6 |

## Plan des jalons à jour (6 novembre 2026)

Ce plan réconcilie le prompt de démarrage, le complément du 5 novembre (rôles, administration, tableaux de bord) et le complément n°2 du 6 novembre (recentrage, fiabilité, alertes, ESN revendeur). **En cas de différence, le complément n°2 prime**, en particulier : un tableau de bord par rôle n'est plus demandé, seuls les écrans listés au jalon J5 le sont. Références : `docs/10-roles-administration-cockpits.md`, `docs/11-demo-resserree-et-fiabilite.md`, `docs/07-integrations.md` § 3 bis.

| Jalon | Périmètre retenu | Part au backlog (code non écrit) |
|---|---|---|
| **J0** | **Fait.** Ajouts du 6 novembre : modèle de menace v1.1 (alertes, mode ombre, données de pilote, revendeur, dépôt public), garde-fou contre les données réelles dans le dépôt public. | |
| **J1** | **Rédigé, en attente de votre accord** (`docs/spec-mvp.md`, `docs/modele-demande-donnees-pilote.md`). Spec limitée au périmètre de la démo. Parcours des rôles actifs : `super_admin` (par script), `partner_admin`, `partner_technician`, `org_admin`, `end_user`, plus la capacité de valideur suppléant. Parcours d'administration : nouvelle ESN (script), nouveau client créé par l'ESN (formulaire simple), client direct, import des salariés (Entra ID ou CSV), départ d'un technicien, fin de contrat ESN. Contrat des capacités, schéma, moteur d'automatisations, découpage en commits. **En plus :** `docs/modele-demande-donnees-pilote.md`. Questions au fondateur : voir ci-dessous. | Parcours des autres rôles (`platform_support`, `partner_manager`, `org_technician`, `org_viewer`, `auditor`) |
| **J2** | **Fait et validé par le fondateur le 15 novembre 2026** (10 migrations, 277 vérifications, 33 mutations sur 33, graine de démonstration, CI « Base de données »). Périmètre d'origine : migrations du prompt (organisations typées `platform` / `partner` / `client`, appartenances, relations ESN-client, assignations, accès d'assistance, invitations, revues d'accès, conversations, tickets, connecteurs avec Vault, base de connaissance avec pgvector, plannings de relève, rapports de passation, incidents, règles et exécutions d'automatisations, `action_requests`, politiques et délégations d'approbation, journal d'audit en insertion seule). **Ajouts du 6 novembre :** `alert_sources`, `alerts`, `alert_events`, `response_ratings` (notes des techniciens), `partner_pricing` (prix partenaire et marge de l'ESN). Les 10 rôles existent dans le schéma (il accueille tout) même si seuls 5 sont utilisés. Script d'isolation : technicien non assigné ou assignation expirée = rien ; relation révoquée = tout coupé ; super administrateur sans accès d'assistance = rien. Migrations à appliquer par le fondateur. | |
| **J3** | **Fait et validé par le fondateur le 16 novembre 2026** (13 migrations, 258 tests Deno, 365 vérifications SQL, 112 + 62 mutations détectées, revue `docs/revue-securite-j3.md`, migration 13 appliquée et vérifiée sur le projet réel). Périmètre d'origine : Orchestrateur, circuit des actions de niveau 1, revérification serveur de l'organisation active et du rôle à chaque requête, réauthentification MFA (créer une organisation, approuver une relation, déléguer, changer un niveau d'autonomie, ouvrir un accès d'assistance). **Ajout :** mode ombre configurable par organisation et par catégorie, avec retour arrière automatique (une note « Dangereuse », ou un taux de fausses réponses au-dessus de la barre sur une semaine, remet la catégorie en conseil seul). | |
| **J4** | **Fait et validé par le fondateur le 16 novembre 2026** (15 migrations, 409 tests Deno, 436 vérifications SQL, suites complètes de mutations 255 + 108 détectées, revue `docs/revue-securite-j4.md` ; migrations 14 et 15 appliquées et vérifiées sur le projet réel le 16 novembre : 40 tables, tous les contrôles vrais). Périmètre d'origine : Périmètre A seulement : connecteur **GLPI** et connecteur « démo » qui le simule, `docker-compose` GLPI ; **Microsoft 365** (diagnostic, état des services, niveau 1 limité à MFA, mot de passe, déblocage, révocation de sessions ; `docs/permissions-graph.md`) ; **supervision** par webhook générique et schéma normalisé d'alerte (déduplication, regroupement des rafales, anti-battement, fenêtres de maintenance, alerte « non rattachée », table des gravités, silence anormal) ; **corrélation** : incident regroupé, panne Microsoft 365 reconnue si le temps le permet ; **vérification d'identité hors bande** et refus d'une réinitialisation suspecte (non négociable). | Jira SM, iTop, Zabbix, Centreon et leurs `docker-compose` ; toutes les autres automatisations de `docs/07` § 3 |
| **J5** | **Validé le 19 novembre 2026.** Migrations 16 (`second_facteur_obligatoire`, SEC-33), 17 (`widget_salarie`), 18 (`tableaux_de_bord`) et 19 (`acces_administrateur`) **appliquées et vérifiées sur le projet réel le 19 novembre 2026** : 40 tables, tous les contrôles automatiques vrais (dont 2.7, 9.6, 9.7 et 9.8), extensions pg_cron, pgcrypto, supabase_vault et vector. Écrans : **technicien** (file unifiée, boîte de validation, notation des réponses), **ESN** (tous les clients avec zoom, rapport mensuel à sa marque, tableau d'opportunités, revenu et marge, création de client, relations ESN-client, assignations), **administrateur client** (accès et suppléance, état du support), **widget de chat** du salarié, et l'écran **« Qualité de Relève »** (ESN et administrateur client, vrais chiffres avec effectifs). Skills : `ui-ux-pro-max`, `impeccable`, `dataviz`, `design-critique`, `ux-review`, `accessibility-review`. | Tous les autres écrans (plateforme, direction, auditeur, salarié complet) |
| **J6** | Évaluation : jeu synthétique dans le dépôt (en CI), **jeu réel anonymisé hors dépôt**, barres de passage de `docs/11` § 2, comparaison Mistral Small et Medium (qualité, coût, délai), tests d'abus de rôle et de suppléance, rapport `docs/evaluation.md`. | |
| **J7** | Conformité et exploitation uniquement (brouillons à faire relire par un juriste : registre, AIPD, DPA, mentions AI Act art. 50, conservation, plan de réponse à incident, sous-traitants, sauvegarde testée, page « Sécurité »). | Tous les connecteurs du lot B |
| **J8** | Mise en ligne pas à pas ; compte super administrateur dédié protégé par passkey ; vue ESN multi-clients dans le scénario de démonstration. **Ajout :** pas à pas pour monter le jeu d'évaluation avec les pilotes (consentement, anonymisation, envoi). | |

### Pivot envisagé : ticketing intelligent (décembre 2026)

Le fondateur étudie le passage de Relève à un outil de ticketing intelligent. Chaque ticket y suit une voie de résolution : matériel, logiciel (script préparé et relu par un technicien), ou transfert à l'équipe infrastructure ou à l'éditeur avec un dossier prérempli. L'étude de marché et d'antériorité du 30 novembre 2026 est tenue hors du dépôt. **Rien n'est encore développé pour ce pivot** : les règles non négociables de `CLAUDE.md` restent en vigueur tant que le fondateur ne les a pas changées.

**Décision du 2 décembre 2026 : la promesse.** « **24 h, zéro ticket orphelin** ». Elle remplace l'idée de départ « 100 % des tickets clos en 48 h », que les mesures publiées rendent intenable : au mieux 54 % des incidents résolus en un jour ouvré (MetricNet, 2023).

| Point | Décision |
|---|---|
| Ce qui est garanti | Chaque ticket est **résolu et vérifié, ou confié avec un dossier complet au bon responsable** (technicien, équipe infrastructure, éditeur ou constructeur) dans les 24 h. La garantie porte sur l'absence de ticket sans responsable ni plan, pas sur la résolution, qui dépend souvent de tiers. |
| Ce qui est mesuré et publié | Le taux réel de tickets résolus en 24 h et le taux de réouverture à 7 jours, chaque mois, avec leurs effectifs, dans le rapport à la marque de l'ESN. Ils ne sont pas garantis. |
| Décompte | **Jours ouvrés** : le compteur tourne du lundi au vendredi et s'arrête le week-end et les jours fériés. **Option 7 jours sur 7** pour les clients qui ont une astreinte le week-end. |
| Pauses | Le compteur s'arrête, de façon **visible** dans le ticket et le rapport, quand on attend le salarié, quand un tiers a été saisi avec son dossier, ou pendant une panne globale confirmée par un incident regroupé (règle déjà codée). Chaque pause porte sa raison. |

À confirmer avec les premières ESN, avant d'écrire l'horloge :
- les engagements intermédiaires proposés, à savoir la prise en main en moins de 4 heures ouvrées et le dossier tiers transmis en moins de 8 heures ouvrées ;
- la plage horaire de référence d'un client ;
- la forme de la garantie : un avoir plafonné si l'engagement n'est pas tenu.

**Décisions du 2 décembre 2026 (suite)** :
- la règle « jamais un script généré par l'IA » est **levée sous conditions** (règle 8 de `CLAUDE.md`, `docs/12` § 5, menace M24 révisée) ;
- chaque ticket reçoit une solution ou une **redirection directe vers le bon service** : matériel, logiciel du poste, logiciel interne, éditeur, infrastructure ;
- les tickets sont **natifs**, synchronisés avec GLPI quand le client l'utilise ;
- le test de Copilot se fait sur le **tenant de test du fondateur, hors employeur**.

**Le pivot démarre (jalon P1)** : cadrage `docs/12-plateforme-ticketing.md`, règles et modèle de menace (M41 à M44), migration 21 (tickets natifs, horloge, annuaire) avec ses tests et mutations, plan de test de Copilot. **J6 est mis en pause** : son banc d'évaluation sera repris pour le tri en voies (P5) ; l'évaluation réelle reprendra quand la clé OVHcloud sera utilisable.

Encore ouverts : le rôle exact de Copilot (piste A ou B, `docs/12` § 6), le nom, les engagements intermédiaires à confirmer avec les ESN, les critères d'arrêt.

### Backlog produit ordonné (hors démo)

On n'écrit pas leur code avant le premier client payant. Le schéma et les interfaces de connecteurs les accueillent déjà (`docs/11` § 1).

| Ordre | Contenu |
|---|---|
| 1 | Ce que le **premier client payant** utilise : son outil de ticketing, son RMM, sa supervision |
| 2 | Adaptateurs Zabbix et Centreon, Jira Service Management |
| 3 | **E-mail vers alerte** (outils qui ne savent qu'envoyer un mail) |
| 4 | RG System, NinjaOne, Atera, ScreenConnect, iTop, TeamsWork, PRTG, Freshservice, Zendesk |
| 5 | Écrans plateforme, direction, auditeur complet, salarié complet ; rôles restants |
| 6 | Automatisations de prévention et d'organisation du support (`docs/07` § 3.2 et 3.4) |
| 7 | Boîtes mail, licences, arrivées et départs ; relais Relève pour l'AD local ; EasyVista et les autres RMM |

**Exception :** un élément du backlog peut être ajouté avant le premier client payant seulement si **un pilote en donne l'accès** et si **la barre de fiabilité est déjà franchie** sur le périmètre existant. **La sécurité ne fait jamais partie de ce qu'on réduit.**

### Ajouts de J5 (sécurité, à reprendre plus tard)

- **B31** Politique de sécurité du contenu : remplacer l'exception `style-src-elem 'unsafe-inline'` (élément `<style>` du dialogue accessible) par un nonce par requête (serveur Node ou intergiciel Cloudflare).
- **B32** Limites de débit de Supabase Auth comptées par adresse IP : derrière la passerelle, toutes les connexions partagent les adresses de l'hébergeur. Régler les seuils au déploiement, surveiller pendant le pilote ; envisager une limite par adresse e-mail dans la passerelle.
- **B33** Une personne du personnel d'un client (technicien de la DSI) qui est aussi salariée de ce client ne peut pas utiliser le widget avec la même adresse (un seul rôle par organisation) : décider s'il faut l'autoriser.
- **B34** Textes fixes du serveur (messages automatiques du fil) en anglais quand l'interface est en anglais.
- **B35** Formulaires de création à l'écran : nouveau client et invitation de son administrateur (ESN), assignation d'un technicien (ESN), suppléance de validation (administrateur du client et valideurs), connexion GLPI (administrateur du client). Les opérations `client.create`, `invitation.create`, `assignment.create`, `delegation.create` et `connector.create_glpi` existent et sont testées dans la fonction `admin` ; il manque les écrans et la liste des personnes à choisir. À faire avant la démonstration à un premier client.
- **B36** Retirer l'exception de failles connues GHSA-fc5q-39xc-vjpf (picomatch) dès qu'une version corrigée a plus de 7 jours, et au plus tard le 17 décembre 2026, date à laquelle le contrôle « Chaîne d'approvisionnement » échouera de nouveau de lui-même.

### Ajouts de J6 (à reprendre plus tard)

- **B37** Afficher les notifications de suppléance (migration 20) dans la console du technicien et sur l'écran de l'administrateur du client, avec un envoi par e-mail quand le service d'envoi sera choisi. Elles sont déjà écrites en base et lisibles par leur seul destinataire.
- **B38** Recalibrer le seuil de recherche (`KB_MIN_SCORE`) avec le modèle de vecteurs de production (`mistral-embed`) : le calibrage de J6 est fait avec `bge-m3`, seul modèle de vecteurs disponible sans clé chez OVHcloud.

### Barres de fiabilité (propositions, à calibrer avec les pilotes)

Source : `docs/11` § 2. Jamais de pourcentage sans son effectif ; avec 100 demandes l'incertitude est d'environ 8 points, viser 300 par catégorie avant de conclure.

| Indicateur | Barre avant les réponses directes |
|---|---|
| Correcte et utile | 80 % ou plus |
| Fausse mais affirmée avec assurance | 2 % ou moins |
| Dangereuse | zéro |
| Escalade justifiée | 90 % ou plus |
| Escalade manquée | 3 % ou moins |
| « Je ne sais pas » à propos | 95 % ou plus |
| Niveau 1 : actions préparées avec la bonne cible | 100 % sur au moins 50 actions, aucune exécution sur le mauvais compte |

### Création de client par une ESN (décision du 5 novembre)

- À la création, la relation ESN-client est créée en même temps, active, pour que l'ESN puisse configurer le client.
- L'ESN invite l'administrateur du client ; à l'activation de son compte, il voit la relation, la confirme ou la réduit, et garde le droit de la révoquer seul.
- Réauthentification MFA de l'administrateur ESN, notification au super administrateur, plafond de clients selon l'offre partenaire.
- Le client est rattaché à l'offre partenaire de l'ESN pour la facturation, et lui reste rattaché (Relève ne le démarche jamais).
- Un client créé par une ESN ne peut pas être rattaché à une autre ESN sans l'accord de son administrateur.

### Décisions du fondateur sur l'ESN revendeur (6 novembre 2026)

| Sujet | Décision | Ce qui reste à faire |
|---|---|---|
| Remise revendeur | **Paliers selon le volume : 25 %, 30 %, 35 %** | Fixer les seuils de clients actifs ; contrat revendeur à faire relire par un juriste. Le schéma `partner_pricing` porte le palier, il ne fige pas les seuils |
| Engagement minimal | **Aucun pendant les pilotes, puis 12 mois** à la signature du premier contrat payant | Rédiger la clause, relecture par un juriste |
| Marque blanche | **Oui, interface et rapports sans mention** « propulsé par Relève » | Relève reste nommé comme **sous-traitant** dans la liste des sous-traitants et le contrat de l'ESN avec son client (RGPD, art. 28 : à confirmer par un juriste). La marque blanche ne couvre donc ni le contrat ni la liste des sous-traitants |
| Kit de vente de l'ESN | **Pas dans la démo** : seulement le rapport à sa marque, le tableau d'opportunités et la marge visible | Démonstration en un clic, calculateur de valeur et modèles de proposition et de contrat vont au backlog (avec le premier partenaire payant) |

### Décisions de cadrage prises pour J1 (6 novembre 2026)

| Sujet | Décision |
|---|---|
| Incidents dans la démo | **Fin d'incident incluse** avec l'incident regroupé (prévenir les utilisateurs, proposer la clôture des tickets enfants après confirmation). **Panne localisée au backlog** : elle dépend de la qualité de l'inventaire des sites de chaque client |
| ESN avant l'activation par le client | L'ESN **prépare** (GLPI, import des salariés par fichier, plannings), mais **aucune action de niveau 1 et aucune connexion Microsoft 365** avant que l'administrateur du client ait activé son compte |

Les questions encore ouvertes sont dans `docs/spec-mvp.md` § 17.
