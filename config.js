// ===== Réglages de l'application Badminton =====
// 1. Collez ici l'URL et la clé publique de votre projet Supabase
//    (Supabase > Project Settings > API : "Project URL" et clé "anon public" / "publishable").
//    Laissées vides, l'application fonctionne en mode démonstration (réponses gardées sur l'appareil).
// 2. Mettez à jour la liste des vacances scolaires de la zone A chaque année.
//    debut = premier jour de vacances (samedi, après la fin des cours)
//    fin   = jour de la reprise des cours (ce jour-là, horaires normaux)
window.BADMINTON_CONFIG = {
  supabaseUrl: "https://zjvudpqagwpqydkwbrta.supabase.co/rest/v1/",
  supabaseKey: "sb_publishable_E-9ksgrsH-sumBJp7AEvWw_AjcHil-x",
  vacances: [
    { nom: "Toussaint 2026",           debut: "2026-10-17", fin: "2026-11-02" },
    { nom: "Noël 2026",                debut: "2026-12-19", fin: "2027-01-04" },
    { nom: "Hiver 2027",               debut: "2027-02-13", fin: "2027-03-01" },
    { nom: "Printemps 2027",           debut: "2027-04-10", fin: "2027-04-26" },
    { nom: "Pont de l'Ascension 2027", debut: "2027-05-07", fin: "2027-05-10" },
    { nom: "Été 2027",                 debut: "2027-07-03", fin: "2027-09-02" },
    { nom: "Toussaint 2027",           debut: "2027-10-23", fin: "2027-11-08" },
    { nom: "Noël 2027",                debut: "2027-12-18", fin: "2028-01-03" },
    { nom: "Hiver 2028",               debut: "2028-02-19", fin: "2028-03-06" },
    { nom: "Printemps 2028",           debut: "2028-04-22", fin: "2028-05-09" },
    { nom: "Pont de l'Ascension 2028", debut: "2028-05-25", fin: "2028-05-29" }
  ]
};
