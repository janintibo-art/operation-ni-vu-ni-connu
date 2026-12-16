# Consigne Claude — prochaine livraison proposée V19
Lire CONTEXTE.md et le rapport d'audit V18. Conserver le commit de référence, sauvegardes et GLB existants. Ne pas commencer C02. Priorité : fiabilisation du socle et instrumentation, pas d'extension de la carte. Ne pas remplacer des modèles HD par des primitives pour gagner du temps.

1. Reproduire les 112 tests existants. Joindre résultat XML et avertissements. Vérifier l'export Windows.
2. Ajouter un mode diagnostic non intrusif : version/commit, mode PC/VR réel, runtime, résolution, FPS, temps CPU/GPU disponibles (indiquer indisponible sinon), draw calls, primitives, VRAM si accessible. Exporter CSV horodaté. Pas de mesures inventées.
3. Contrôler P01 : documenter le choix exploration obligatoire ou anticipation ; ajouter les tests correspondants. Tester les deux voies avec interactions réelles UI, pas seulement appels de services. Préserver les checkpoints et le format des sauvegardes.
4. Effectuer un premier contrôle de confort VR : capsule près des murs, recentrage, contrôleurs et carnet. Si aucun casque disponible, marquer NON TESTÉ et livrer recette à Tibo. Prévoir réglages de locomotion et pause dans les prochaines itérations ; ne pas déclarer fini si seulement simulé.
5. Joindre inventaire des 3 GLB : triangles, surfaces, textures, rig, doigts, animations, LOD. Comparer captures de face et en jeu aux références Julo/Boulon/Kranz. Lister les défauts, ne pas annoncer une validation artistique automatique. Montrer notamment Kranz dans un dialogue normal.
6. Mesurer avant d'optimiser : forêt actuelle versus partition en cellules sur une branche ou option de comparaison, murs CSG et ombres. Éviter de dégrader l'image ; conserver A/B et le profil PC. Si pas de GPU/casque, livrer instrumentation seulement et indiquer les mesures absentes.
7. Livrer dans l'archive de modifications habituelle du projet, accompagnée de la liste des fichiers touchés, tests, captures natives, limites et plan de retour arrière. Ne pas incrémenter une validation G1–G5 sans preuve. Ne pas mélanger modifications gameplay majeures et refonte graphique complète dans la même livraison.

Critère de clôture V19 proposé : aucune régression CI, diagnostic utilisable, problèmes P01 documentés/testés, preuves de ce qui a réellement été testé, blocages matériels listés. V19 n'est pas la validation finale du chapitre 1.
