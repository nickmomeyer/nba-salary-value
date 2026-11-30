# name_key.R
# Turns a player name into a simple key so that spelling differences between
# sources (accents, punctuation, capital letters, Jr./III) do not block a match.
# The original name is always kept next to the key.
#
# Suffixes are dropped, so a father and son could share a key. Duplicate keys
# must therefore be checked before joining.

make_name_key <- function(name) {
  name |>
    stringi::stri_trans_general("Any-Latin; Latin-ASCII") |> # Jokić -> Jokic
    stringr::str_to_lower() |>
    stringr::str_remove_all("[.'`’]") |> # P.J. -> pj, De'Aaron -> deaaron
    stringr::str_replace_all("[^a-z0-9]+", " ") |> # hyphens become spaces
    stringr::str_squish() |>
    stringr::str_remove(" (jr|sr|ii|iii|iv|v)$")
}
