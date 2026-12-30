// Shows only the entries this page cites, so many pages can share one
// references.bib. A page without citations shows them all: a list of publications.
(function(){
  var cited={},any=false;
  document.querySelectorAll('.cite a[href^="#ref-"]').forEach(function(a){cited[a.getAttribute("href").slice(1)]=any=true});
  if(any)document.querySelectorAll(".bibliography>[id^=ref-]").forEach(function(e){if(!cited[e.id])e.remove()});
})();
