# Plateforme de ticketing « 24 h, zéro ticket orphelin »

> Statut : **cadrage du pivot, jalon P1** (2 décembre 2026). Ce document complète `docs/spec-mvp.md` ; tout ce qui n'y est pas changé ici reste valable (isolation, audit, circuit des actions, suppléance, alertes, design « Signal »). Nom de travail : Relève, jusqu'à la décision sur le nom.

## 0. Décisions du fondateur

| Date | Décision |
|---|---|
| 2 décembre 2026 | Promesse **« 24 h, zéro ticket orphelin »**, décompte en jours ouvrés, option 7 jours sur 7, pauses visibles (`docs/backlog.md`) |
| 2 décembre 2026 | Règle « jamais un script généré par l'IA » **levée sous conditions** (§ 5, règle 8 de `CLAUDE.md`, menace M24 révisée) |
| 2 décembre 2026 | Chaque ticket reçoit **une solution ou une redirection directe vers le bon service**, quelle que soit la panne : matériel, logiciel du poste, logiciel interne, éditeur, infrastructure |
| 2 décembre 2026 | **Ticket natif**, synchronisé avec GLPI quand le client l'utilise déjà |
| 2 décembre 2026 | Le fondateur dispose d'un **tenant Microsoft de test à lui**, hors employeur : c'est là que se fait le test de Copilot (§ 6) |

## 1. La promesse et ce qui la prouve

« 24 h, zéro ticket orphelin. » Chaque ticket est **résolu et vérifié**, ou **confié avec un dossier complet au bon responsable**, dans les 24 heures comptées. La garantie porte sur l'absence de ticket sans responsable ni plan ; la résolution dépend souvent de tiers, elle est mesurée et publiée, pas garantie.

| Engagement | Définition dans la plateforme | Preuve |
|---|---|---|
| Zéro ticket orphelin | Avant l'échéance, le ticket a un **responsable** (un technicien nommé, ou un service de l'annuaire) et un **plan**, et, s'il est confié à un service, le **dossier lui a été transmis** ; ou il est résolu et vérifié | Heure de l'engagement tenu, calculée par la base (`engagement_met_at`), journal d'audit |
| Résolution mesurée | Part des tickets résolus et vérifiés avant l'échéance, et part rouverte dans les 7 jours | Rapport mensuel avec effectifs (P5) |
| Échéance | Calculée par la base, jamais saisie : 24 h comptées à partir de la réception | Fonction `private.ticket_deadline` (§ 4) |

À confirmer avec les premières ESN : prise en main en moins de 4 heures ouvrées, dossier tiers transmis en moins de 8 heures ouvrées, plage horaire de référence, forme de la compensation (avoir plafonné).

## 2. Les voies de résolution

Chaque ticket reçoit une **voie** au tri. La voie décide de qui est responsable et de ce qui prouve la résolution. Le tri ne fait que proposer : le technicien peut changer la voie, et le changement est journalisé.

| Voie (`path`) | Exemples | Ce que fait la plateforme | Responsable | Résolu quand |
|---|---|---|---|---|
| `identity` Identité et accès | Mot de passe, compte bloqué, double authentification, sessions | Réponse de libre-service si une fiche existe ; sinon action préparée (circuit de Relève, validée par un technicien) | Technicien nommé | Action exécutée et confirmée par le demandeur |
| `workstation_software` Logiciel du poste | Installation, paramétrage, mise à jour, application qui plante sur un poste | **Paire de scripts** détection et correction préparée, analysée, relue (§ 5) ; ou procédure de la base de connaissance | Technicien nommé | Le script de détection passe sur le poste, et le demandeur confirme |
| `hardware` Matériel | Écran, clavier, imprimante, batterie, disque, poste qui ne démarre plus | Diagnostic guidé, actions correctives sûres (pilote, redémarrage, mise à jour) ; sinon remplacement : dossier préparé pour l'équipe parc ou le constructeur (garantie) | Technicien nommé, ou service « constructeur » ou « parc » | Matériel remplacé ou réparé, confirmé par le demandeur |
| `business_app` Logiciel interne | Application métier développée ou opérée en interne, intranet | Redirection **directe** vers l'équipe propriétaire de l'annuaire, avec un dossier prérempli (symptôme, poste, utilisateur, heure, captures) | Service « équipe interne » | L'équipe clôt ; le demandeur confirme |
| `vendor` Logiciel d'éditeur | Panne ou anomalie d'un logiciel tiers (ERP, comptabilité, antivirus…) | Redirection vers le **support de l'éditeur** de l'annuaire (contrat, contact, portail, informations exigées), dossier prérempli | Service « éditeur » | Le correctif de l'éditeur est appliqué et vérifié |
| `infrastructure` Infrastructure | Serveur, réseau, stockage, sauvegarde, plusieurs personnes touchées | Redirection vers l'équipe infrastructure ; rattachement à un incident regroupé si une alerte de supervision est confirmée | Service « infrastructure » | Incident résolu ; tickets rattachés clos ensemble |
| `request` Question ou demande | Comment faire, demande de matériel ou d'accès | Réponse sourcée, ou demande de service confiée au bon service | Technicien nommé ou service | Réponse acceptée, ou demande livrée |

**Panne globale** (Microsoft, éditeur, panne d'infrastructure confirmée) : le ticket est rattaché à l'incident regroupé et le compteur se met en pause tant que l'incident est ouvert. Le critère est l'incident regroupé de Relève, déjà codé : une alerte confirmée, pas une appréciation au cas par cas.

## 3. Cycle de vie et « ticket orphelin »

Les états de travail existants (`new`, `open`, `pending`, `solved`, `closed`, compatibles avec GLPI) restent. La plateforme ajoute ce qui sert la promesse :

- `path` : la voie ;
- `owner_user_id` **ou** `owner_service_id` : le responsable, jamais les deux ;
- `plan` : le plan de résolution, en une ou quelques phrases, masqué avant stockage ;
- `dossier_sent_at` : heure de transmission du dossier à un service ;
- `resolved_at`, puis `verified_at` et `verification` (`detection_script`, `requester_confirmed`, `technician_check`) ;
- `due_at` : l'échéance, **calculée par la base**, vide pendant une pause ouverte ;
- `engagement_met_at` : première heure où l'engagement est tenu, **calculée par la base**.

Un ticket est **orphelin** quand l'échéance est passée sans que l'engagement soit tenu. La base l'indique (`private.ticket_engagement`) ; personne ne peut le maquiller en saisissant une échéance ou une heure (menace M44).

## 4. L'horloge

- **24 heures comptées** à partir de la réception du ticket.
- **Jours ouvrés** (par défaut) : le compteur tourne en continu du lundi 0 h au vendredi 24 h, heure locale du client, et s'arrête le week-end et les **jours fériés français**, calculés par la base : jours fixes, lundi de Pâques, Ascension, lundi de Pentecôte, plus le Vendredi saint et le 26 décembre en Alsace-Moselle. Un ticket reçu le vendredi à 17 h a pour échéance le lundi à 17 h.
- **Option 7 jours sur 7** pour les clients qui ont une astreinte le week-end : le compteur ne s'arrête jamais.
- **Pauses visibles**, chacune avec une raison d'une liste fermée, un auteur et une heure :
  - `awaiting_requester` : on attend le salarié (réponse, disponibilité de son poste) ;
  - `third_party` : un service de l'annuaire a reçu le dossier ; la pause exige ce service ;
  - `global_outage` : un incident regroupé est ouvert ; la pause exige cet incident.

  Une seule pause ouverte à la fois ; une pause se termine, elle ne s'efface pas.
- Le mode, le fuseau et le calendrier sont **copiés sur le ticket à sa création** : changer la politique du client ne réécrit pas l'histoire.
- La durée de 24 heures est prise en heures réelles : un passage à l'heure d'été, qui tombe toujours un dimanche en Europe, ne change rien en jours ouvrés.

## 5. Scripts préparés par l'IA : les conditions

La règle « jamais un script généré par l'IA » est levée **sous ces conditions**, toutes obligatoires. Elles suivent le guide de l'ANSSI sur l'IA générative (PA-102, avril 2024 : R9 pas d'action critique automatisée, R27 pas d'action automatique déclenchée par une entrée non maîtrisée, R29 tout journaliser, R30 pas d'exécution automatique de code généré par IA) et le bulletin CERT-FR CERTFR-2026-ACT-016 (validation humaine avant toute commande système).

1. **Jamais d'exécution automatique.** Un technicien nommé lit le script, voit son empreinte, et le lance lui-même (P3), ou le déclenche par Intune avec sa propre identité (P4). Le niveau 2 n'existe toujours pas.
2. **Toujours une paire** : un script de **détection** (le problème est-il là ?) et un script de **correction**. La résolution n'est déclarée que si la détection passe ensuite sur le poste.
3. **Analyse avant tout affichage** : PSScriptAnalyzer et une liste d'interdits maison. Sont interdits : téléchargement ou exécution de code distant ; `Invoke-Expression` ; code encodé ; désactivation d'une protection (antivirus, pare-feu, journalisation, UAC) ; création ou modification de comptes, de groupes ou de droits ; effacement de journaux ; suppression ou chiffrement de masse ; lecture de secrets. **Un script qui échoue l'analyse n'est jamais montré** : le ticket passe à un humain.
4. **Le ticket est une donnée.** Le modèle reçoit la voie, la catégorie et des paramètres validés (application, version, poste), jamais une commande copiée du ticket (menace M41).
5. **Le poste du demandeur seulement.** Jamais un groupe de postes ou un serveur.
6. **Une seule régénération** après un échec, avec le résultat de la détection en entrée, puis passage à un humain.
7. **Tout est journalisé** : script, empreinte, résultat de l'analyse, valideur, poste, résultat de la détection. Pour une exécution par Intune : script signé, compte de service à droits minimaux.
8. **Les scripts de la liste blanche du client restent prioritaires** quand l'un d'eux couvre le cas.

L'analyse PowerShell ne tourne pas dans les fonctions Deno actuelles : elle demande un petit service séparé, hébergé dans l'UE (P3).

## 6. Microsoft 365 Copilot

**Rôle** : une option du technicien, jamais un maillon automatique. La génération par défaut se fait avec Mistral (données dans l'UE, règle 7), et la vérification se fait sur le poste par le script de détection : Copilot ne voit pas le poste et ne peut rien vérifier.

**Vérifié sur la documentation Microsoft le 2 décembre 2026** : l'API de conversation avec Copilot (`POST https://graph.microsoft.com/beta/copilot/conversations/{id}/chat`) est en **préversion** ; Microsoft écrit « Use of these APIs in production applications is not supported ». Elle ne fonctionne qu'au nom d'une personne connectée (pas d'accès « application »). Surtout, elle exige **toutes** ces permissions : `Sites.Read.All`, `Mail.Read`, `People.Read.All`, `OnlineMeetingTranscript.Read.All`, `Chat.Read`, `ChannelMessage.Read.All`, `ExternalItem.Read.All`. Autrement dit, lire tout le courrier, tous les sites et toutes les discussions du technicien, pour réécrire un script. C'est contraire au moindre privilège (menace M05). La recherche web s'y coupe par `contextualResources.webContext.isWebEnabled = false` ([référence](https://learn.microsoft.com/en-us/microsoft-365/copilot/extensibility/api/ai-services/chat/copilotconversation-chat), [sécurité](https://learn.microsoft.com/en-us/microsoft-365/copilot/extensibility/copilot-apis-security-authentication)).

**Les trois pistes, dans l'ordre retenu :**
- **Test 1, sans code, dès maintenant** : sur le tenant de test, un technicien colle dans Copilot la paire de scripts et le résultat de la détection, puis demande une correction. On note si la proposition passe l'analyse de la plateforme et corrige le problème. Il suffit d'un compte professionnel du tenant (Copilot Chat) ; l'agent Copilot de la piste B pourrait exiger une licence Microsoft 365 Copilot, à vérifier en P3.
- **Piste B, en P3 : la plateforme dans Copilot.** Un agent Copilot appelle une API étroite de la plateforme : lire le ticket, lire le dossier, proposer une révision. La révision repasse par l'analyse et la relecture (§ 5). La plateforme ne demande aucune permission large sur le tenant.
- **Piste A, écartée pour l'instant : Copilot appelé par la plateforme.** L'API est en préversion, non prise en charge en production, et ses permissions sont disproportionnées. À réexaminer si Microsoft la rend disponible en production avec des permissions étroites.

**À vérifier par le fondateur dans le centre d'administration Microsoft 365** (Facturation, puis Vos produits) : Microsoft 365 Copilot, Microsoft 365 E3/E5 ou Windows Enterprise E3/E5 (pour les scripts d'Intune en P4), ou Business Premium.

## 7. L'annuaire des services

Pour chaque client, la liste des services vers lesquels un ticket peut être redirigé : équipes internes propriétaires d'applications, équipe infrastructure, parc, supports d'éditeurs, constructeurs.

| Champ | Contenu |
|---|---|
| `kind` | `internal_team`, `infrastructure`, `fleet`, `vendor`, `manufacturer`, `other` |
| `name`, `covers` | Nom du service et ce qu'il couvre (applications, produits, modèles de poste) : c'est ce que le tri compare |
| Contacts | Adresse e-mail, portail (https seulement), téléphone ; au moins un |
| `contract_ref`, `support_hours` | Numéro de contrat ou de client chez l'éditeur, horaires de support |
| `required_fields` | Les informations que ce service exige dans un dossier (numéro de série, version, captures…) |

Sécurité :
- **L'IA ne choisit qu'une entrée de l'annuaire**, jamais une adresse lue dans un ticket (M42).
- L'annuaire s'écrit par l'administrateur du client ou de son ESN, avec second facteur, jamais directement depuis le navigateur.
- Chaque changement est journalisé et notifié aux administrateurs du client (M43).
- Le premier envoi vers une nouvelle adresse est validé par un technicien.

## 8. Données (migration 21, jalon P1)

- `public.ticket_policies` : politique d'horloge par client (mode, fuseau, calendrier, durée de la promesse).
- `public.service_directory` : l'annuaire des services.
- `public.ticket_clock_pauses` : les pauses de l'horloge.
- `public.tickets` : colonnes de la promesse (§ 3), règles de cohérence, échéance et engagement calculés par la base.
- Fonctions :
  - `private.french_holiday`, `private.is_business_day` : calendrier ;
  - `private.ticket_deadline` : échéance, pure et testée ;
  - `private.ticket_engagement` : `met_on_time`, `met_late`, `pending`, `orphan`, `paused` ou `no_clock`.
- Comme partout : RLS (lecture seule pour le navigateur, second facteur exigé), audit, écriture par le service.

## 9. Ce que Relève apporte et ce qui change

**Réutilisé tel quel** :
- isolation entre organisations, rôles, second facteur ;
- journal d'audit, coffre des secrets, client HTTP sûr ;
- passerelle vers les modèles et garde-fous contre l'injection ;
- circuit des actions validées par un humain nommé, suppléance, incident regroupé ;
- banc d'évaluation, chaîne de contrôles de sécurité ;
- design « Signal ».

**Adapté** :
- le tri : les 11 catégories deviennent la voie plus la catégorie ;
- l'orchestrateur du chat devient une entrée parmi d'autres (widget, e-mail, GLPI) ;
- le contrat des capacités ;
- la console, qui devient une file centrée sur l'échéance.

**Nouveau** :
- ticket natif avec horloge ;
- annuaire et dossier prérempli ;
- chaîne des scripts et service d'analyse ;
- voie matériel ;
- rapport « 24 h ».

## 10. Jalons

| Jalon | Contenu | Durée estimée |
|---|---|---|
| **P1** (en cours) | Ce cadrage, règles et modèle de menace, migration 21 (tickets natifs, horloge, annuaire) avec tests, plan de test Copilot | quelques jours |
| **P2** | Entrées (widget, e-mail, GLPI) ; tri en voies ; responsable et plan ; dossier prérempli et redirection ; console centrée sur l'échéance | 2 à 3 semaines |
| **P3** | Scripts : génération, service d'analyse, relecture, lancement par le technicien, vérification par la détection ; test de Copilot (piste B, agent Copilot appelant une API étroite) | 2 à 3 semaines |
| **P4** | Exécution par Intune au nom du technicien sur le tenant de test ; voie matériel et garanties constructeurs | 2 semaines |
| **P5** | Banc d'évaluation des voies (jeu synthétique avec injections), rapport mensuel « 24 h », revue de sécurité, démo | 2 semaines |
| **P6** | Conformité, mise en ligne, pilote mesuré (8 semaines au moins) | 2 à 3 mois |

Chaque jalon s'arrête pour validation, comme J0 à J6.

## 11. Questions ouvertes

1. Le nom (après vérification de la disponibilité de la marque).
2. Les engagements intermédiaires (4 h et 8 h ouvrées) et la plage horaire de référence, à confirmer avec les premières ESN.
3. Les licences du tenant de test (Copilot, Intune et Windows Enterprise), à vérifier par le fondateur (§ 6).
4. Les critères d'arrêt du projet.
