extends RefCounted
## Catalogue partagé. Les identifiants sont stables, indépendants du texte
## et de l'ordre des ressources graphiques. Les succès pourront accorder
## des identifiants via ServeurMonde, jamais directement depuis le client.

const ORNEMENT_INITIAL := "terne"
const TITRE_INITIAL := ""
const ORNEMENTS := {
	"terne": "Le Terne",
	"premier_pigment": "Premier Pigment",
	"eveil_chromatique": "Éveil chromatique",
	"alchimiste_couleurs": "Alchimiste des couleurs",
	"insurrection_chromatique": "Insurrection chromatique",
	"maitre_spectre": "Maître du Spectre",
}
const TITRES := {
	"": "Sans titre",
	"eclat_retrouve": "Éclat retrouvé",
	"reveilleur_couleurs": "Réveilleur de couleurs",
	"alchimiste_spectre": "Alchimiste du Spectre",
	"insoumis_grisaille": "Insoumis à la Grisaille",
	"gardien_fanaux": "Gardien des Fanaux",
}
const INDICES_ATLAS := {
	"terne": Vector2i(0, 0),
	"premier_pigment": Vector2i(1, 0),
	"eveil_chromatique": Vector2i(0, 1),
	"alchimiste_couleurs": Vector2i(1, 1),
	"insurrection_chromatique": Vector2i(0, 2),
	"maitre_spectre": Vector2i(1, 2),
}
