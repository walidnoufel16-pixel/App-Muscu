/* Séance d'une ligne du journal (LOG), d'après sa clé :
   - plan v2 « semaine|séance|exercice » → « semaine|séance » ;
   - séance libre « L|i|exercice » → « L|i » ;
   - Oxa Plan v3 « v3|bloc|semaine|séance|exercice » → « v3|bloc|semaine|séance » (cleSeance, plan3/seance-jour.ts).
   C'est aussi la clé `LigneHist.s` de l'historique. Les clés v2 et libres ne changent pas. */
export const seanceDeCle = (k: string) => {
  const p = k.split("|");
  return p.slice(0, p[0] === "v3" ? 4 : 2).join("|");
};
