#include "opening_book.hpp"
#include "test_support.hpp"
#include <algorithm>
#include <array>
#include <cstdint>
#include <limits>
#include <utility>
#include <vector>

namespace {

using MoveBytes = std::array<uint8_t, 3>;
using Entry = std::pair<uint64_t, std::vector<MoveBytes>>;

constexpr uint64_t MAX_HASH = std::numeric_limits<uint64_t>::max();
constexpr MoveBytes PAWN_ADVANCE = { 24, 23, 7 };
constexpr MoveBytes BISHOP_PROMOTION = { 70, 20 | 0x80, 2 };
constexpr MoveBytes PAWN_DROP = { 81, 40, 7 };
constexpr MoveBytes EMPTY = { 0xFF, 0xFF, 0xFF };

template <typename T>
void append(std::vector<uint8_t> &data, T value) {
	for (size_t i = 0; i < sizeof(T); ++i) {
		data.push_back(static_cast<uint8_t>(value >> (8 * i)));
	}
}

std::vector<uint8_t> make_book(uint32_t moves_per_position, const std::vector<Entry> &entries) {
	std::vector<uint8_t> data = { 'R', 'Y', 'B', 'K' };
	append(data, static_cast<uint32_t>(entries.size()));
	append(data, moves_per_position);
	for (const Entry &entry : entries) {
		append(data, entry.first);
	}
	for (const Entry &entry : entries) {
		for (const MoveBytes &move : entry.second) {
			data.insert(data.end(), move.begin(), move.end());
		}
	}
	return data;
}

std::vector<uint8_t> make_sample_book() {
	return make_book(3, {
			{ 5, { PAWN_ADVANCE, BISHOP_PROMOTION, PAWN_DROP } },
			{ 9, { PAWN_ADVANCE, EMPTY, EMPTY } },
			{ MAX_HASH, { PAWN_DROP, EMPTY, EMPTY } },
	});
}

void test_find() {
	OpeningBook book;
	check(book.find(5, 3).empty() && book.position_count() == 0, "opening book: returns nothing before loading");
	check(book.load(make_sample_book()) && book.position_count() == 3, "opening book: loads a valid book");

	const std::vector<Move> moves = book.find(5, 3);
	check(moves.size() == 3 && moves[0] == Move(2, 6, 2, 5, P, false, false, false) &&
					moves[1] == Move(7, 7, 2, 2, B, true, false, false) && moves[2].is_drop && !moves[2].is_promotion &&
					moves[2].to_col == 4 && moves[2].to_row == 4 && moves[2].piece_type == P,
			"opening book: finds moves in stored order");
	check(!book.find(5, 1).empty() && !book.find(MAX_HASH, 1).empty(),
			"opening book: finds the first and last positions");
	check(book.find(0, 3).empty() && book.find(6, 3).empty() && book.find(10, 3).empty(),
			"opening book: returns nothing for an unknown position");
	check(book.find(5, 2).size() == 2 && book.find(5, 10).size() == 3 && book.find(5, 0).empty() &&
					book.find(5, -1).empty(),
			"opening book: limits moves to the requested count");
	check(book.find(9, 3).size() == 1, "opening book: skips empty slots");
}

void test_rejects_invalid_data() {
	OpeningBook book;
	check(book.load(make_sample_book()), "opening book: loads before the invalid data");

	std::vector<uint8_t> old_format = make_sample_book();
	constexpr std::array<uint8_t, 4> OLD_MAGIC = { 0x47, 0x4F, 0x48, 0x53 };
	std::copy(OLD_MAGIC.begin(), OLD_MAGIC.end(), old_format.begin());
	check(!book.load(old_format), "opening book: rejects the old format");

	std::vector<uint8_t> shorter = make_sample_book();
	shorter.pop_back();
	std::vector<uint8_t> longer = make_sample_book();
	longer.push_back(0);
	std::vector<uint8_t> header_only = make_sample_book();
	header_only.resize(11);
	std::vector<uint8_t> huge_count = make_sample_book();
	std::fill_n(huge_count.begin() + 4, 4, uint8_t{ 0xFF });
	check(!book.load(shorter) && !book.load(longer) && !book.load(header_only) && !book.load({}) &&
					!book.load(huge_count),
			"opening book: rejects a wrong size");

	std::vector<uint8_t> missing_move = make_sample_book();
	missing_move.resize(missing_move.size() - EMPTY.size());
	std::vector<uint8_t> extra_move = make_sample_book();
	extra_move.insert(extra_move.end(), EMPTY.begin(), EMPTY.end());
	std::vector<uint8_t> huge_moves = make_sample_book();
	std::fill_n(huge_moves.begin() + 8, 4, uint8_t{ 0xFF });
	check(!book.load(missing_move) && !book.load(extra_move) && !book.load(huge_moves),
			"opening book: rejects a wrong number of moves");

	check(!book.load(make_book(0, { { 5, {} } })), "opening book: rejects zero moves per position");
	check(!book.load(make_book(1, { { 9, { PAWN_DROP } }, { 5, { PAWN_DROP } } })) &&
					!book.load(make_book(1, { { 5, { PAWN_DROP } }, { 5, { PAWN_DROP } } })),
			"opening book: rejects unsorted hashes");
	check(book.position_count() == 3 && book.find(5, 3).size() == 3,
			"opening book: keeps the loaded book when loading fails");
}

} // namespace

void run_opening_book_tests() {
	test_find();
	test_rejects_invalid_data();
}
