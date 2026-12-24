// Forbidden words (F-052) and where they were said (F-053): the word list, the
// default list of the team, and matching against recognised words. Pure code.
#pragma once

#include <cstddef>
#include <set>
#include <string>
#include <vector>

#include "asr/words.h"

namespace ac::asr {

struct BadVariant {  // another spelling, often what recognisers hear
  std::string text;
  bool risky = false;
  bool conditional = false;  // only right before a word of WordList::next
  std::string prev;          // only right after this word ("như cất")
};

struct BadEntry {
  std::string text;
  std::vector<BadVariant> variants;
  bool risky = false;    // easily a normal word: never selected by itself
  bool enabled = true;
  bool fold = false;     // compare without accents
  bool before = false;   // a word of WordList::before in front: maybe literal
  bool after = false;    // a word of WordList::after behind: maybe literal
  std::string source = "user";  // default | user | learned
};

struct WordList {
  std::vector<BadEntry> entries;
  std::vector<std::string> next, before, after;  // tables S, T, A of F-052
};

inline constexpr size_t kMaxEntries = 1000;

const WordList& default_word_list();
Json to_json(const WordList& list);
// Throws std::invalid_argument: "bad_entry: ..", "duplicate_entry: ..".
WordList word_list_from_json(const Json& j);

struct BadMatch {
  size_t first = 0, count = 0;  // words
  std::string entry;            // main text of the entry
  std::string reason;           // "" | "risky" | "literal"
  bool selected = false;
};

// Longest entry first, left to right, whole syllables, never overlapping.
// `heavy` gets the time ranges with a lot of swearing (5 in 60 s or 3 in 30 s).
std::vector<BadMatch> find_bad_words(const std::vector<Word>& words, const WordList& list, std::vector<Word>* heavy);

// Ranges with 5 of the (sorted) spans in 60 s or 3 in 30 s, joined.
std::vector<Word> heavy_ranges(const std::vector<Word>& spans);

// Phrases the recogniser is told to listen for in the second pass (F-053 item
// 12): the sure entries in use, and how they are often said.
std::vector<std::string> hint_phrases(const WordList& list);

// Adds the matches of the second pass (marked "hinted") to the scan `rows` of
// the same clip: {srcStartFl, srcEndFl, entry, selected, ..}. The same place
// counts once; a sure word wins over a doubtful one.
void merge_hinted(Json* rows, const Json& hinted);

}  // namespace ac::asr
