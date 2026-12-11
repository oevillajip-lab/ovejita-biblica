-- La pesca milagrosa también para adultos (como el arca y la aventura).
update public.games
   set age_groups = '{kids_3_6,kids_7_11,teens_12_17,adults}'
 where id = 'pesca_milagrosa';
