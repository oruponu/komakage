#include "opening_book.hpp"
#include "test_support.hpp"
#include "usi_protocol.hpp"
#include <algorithm>
#include <cstdint>
#include <string>
#include <utility>
#include <vector>

namespace {

using StoredMove = std::pair<uint16_t, int16_t>;
using Entry = std::pair<uint64_t, std::vector<StoredMove>>;

constexpr uint16_t MOVE_7G7F = 3095;
constexpr uint16_t MOVE_2G2F = 8900;
constexpr uint16_t MOVE_8H2B_PROMOTION = 18496;
constexpr uint16_t DROP_PAWN_5E = 11304;
constexpr uint16_t EMPTY = 0xFFFF;

const std::string START(Usi::STARTPOS_SFEN);
const std::string EXCHANGE = "lnsgkgsnl/1r5b1/pppppp1pp/6p2/9/2P6/PP1PPPPPP/1B5R1/LNSGKGSNL b - 3";
const std::string DROP = "4k4/9/9/9/9/9/9/9/4K4 b P 1";

BoardState board_of(const std::string &sfen) {
	return *BoardState::from_sfen(sfen);
}

uint64_t key_of(const std::string &sfen) {
	return board_of(sfen).get_zobrist_hash() >> 16;
}

template <typename T>
void append(std::vector<uint8_t> &data, T value) {
	for (size_t i = 0; i < sizeof(T); ++i) {
		data.push_back(static_cast<uint8_t>(static_cast<uint64_t>(value) >> (8 * i)));
	}
}

std::vector<uint8_t> make_book(uint32_t moves_per_position, const std::vector<Entry> &entries) {
	std::vector<uint8_t> data = { 'K', 'M', 'B', 'K' };
	append(data, static_cast<uint32_t>(entries.size()));
	append(data, moves_per_position);
	for (const Entry &entry : entries) {
		append(data, static_cast<uint32_t>(entry.first >> 16));
	}
	for (const Entry &entry : entries) {
		append(data, static_cast<uint16_t>(entry.first));
	}
	for (const Entry &entry : entries) {
		for (const StoredMove &move : entry.second) {
			append(data, move.first);
		}
	}
	for (const Entry &entry : entries) {
		for (const StoredMove &move : entry.second) {
			append(data, move.second);
		}
	}
	return data;
}

std::vector<uint8_t> make_sample_book() {
	std::vector<Entry> entries = {
		{ key_of(START), { { MOVE_2G2F, 35 }, { MOVE_7G7F, -120 }, { EMPTY, 0 } } },
		{ key_of(EXCHANGE), { { MOVE_8H2B_PROMOTION, 7 }, { EMPTY, 0 }, { EMPTY, 0 } } },
		{ key_of(DROP), { { DROP_PAWN_5E, 10000 }, { EMPTY, 0 }, { EMPTY, 0 } } },
	};
	std::ranges::sort(entries);
	return make_book(3, entries);
}

void test_find() {
	OpeningBook book;
	check(book.find(board_of(START), 3).empty() && book.position_count() == 0,
			"opening book: returns nothing before loading");
	check(book.load(make_sample_book()) && book.position_count() == 3, "opening book: loads a valid book");

	const std::vector<BookMove> moves = book.find(board_of(START), 3);
	check(moves.size() == 2 && moves[0].move == Move(7, 6, 7, 5, P, false, false, false) && moves[0].score == 35 &&
					moves[1].move == Move(2, 6, 2, 5, P, false, false, false) && moves[1].score == -120,
			"opening book: finds moves and scores in stored order");

	const std::vector<BookMove> promotion = book.find(board_of(EXCHANGE), 3);
	check(promotion.size() == 1 && promotion[0].move == Move(1, 7, 7, 1, B, true, false, true),
			"opening book: decodes a promotion");
	const std::vector<BookMove> drop = book.find(board_of(DROP), 3);
	check(drop.size() == 1 && drop[0].move.is_drop && !drop[0].move.is_promotion && drop[0].move.piece_type == P &&
					drop[0].move.to_col == 4 && drop[0].move.to_row == 4,
			"opening book: decodes a drop");

	check(book.find(board_of("4k4/9/9/9/9/9/9/9/4K4 w P 1"), 3).empty(),
			"opening book: returns nothing for an unknown position");
	check(book.find(board_of(START), 1).size() == 1 && book.find(board_of(START), 10).size() == 2 &&
					book.find(board_of(START), 0).empty() && book.find(board_of(START), -1).empty(),
			"opening book: limits moves to the requested count");
	check(promotion.size() == 1, "opening book: skips empty slots");
}

void test_find_key() {
	std::vector<Entry> entries = { { key_of(START), { { MOVE_7G7F, 1 } } }, { key_of(DROP), { { DROP_PAWN_5E, 2 } } } };
	std::ranges::sort(entries);
	OpeningBook book;
	check(book.load(make_book(1, entries)) && book.find(board_of(START), 1).size() == 1 &&
					book.find(board_of(DROP), 1).size() == 1,
			"opening book: finds the first and last positions");

	const uint64_t key = key_of(START);
	check(book.load(make_book(1, { { key - 1, { { MOVE_2G2F, 1 } } }, { key, { { MOVE_7G7F, 2 } } },
										 { key + 1, { { MOVE_2G2F, 3 } } } })),
			"opening book: loads keys that share the upper 32 bits");
	const std::vector<BookMove> moves = book.find(board_of(START), 1);
	check(moves.size() == 1 && moves[0].score == 2, "opening book: tells apart keys that share the upper 32 bits");

	check(book.load(make_book(2, { { key, { { MOVE_7G7F, 1 }, { DROP_PAWN_5E, 2 } } } })) &&
					book.find(board_of(START), 1).empty(),
			"opening book: returns nothing when a stored move is not legal");
}

void test_rejects_invalid_data() {
	OpeningBook book;
	check(book.load(make_sample_book()), "opening book: loads before the invalid data");

	std::vector<uint8_t> old_format = make_sample_book();
	std::ranges::copy(std::string("RYBK"), old_format.begin());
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

	constexpr size_t STORED_MOVE_SIZE = 4;
	std::vector<uint8_t> missing_move = make_sample_book();
	missing_move.resize(missing_move.size() - STORED_MOVE_SIZE);
	std::vector<uint8_t> extra_move = make_sample_book();
	extra_move.resize(extra_move.size() + STORED_MOVE_SIZE);
	std::vector<uint8_t> huge_moves = make_sample_book();
	std::fill_n(huge_moves.begin() + 8, 4, uint8_t{ 0xFF });
	check(!book.load(missing_move) && !book.load(extra_move) && !book.load(huge_moves),
			"opening book: rejects a wrong number of moves");

	check(!book.load(make_book(0, { { 5, {} } })), "opening book: rejects zero moves per position");
	constexpr uint64_t UPPER = uint64_t{ 1 } << 16;
	check(!book.load(make_book(1, { { 9 * UPPER, { { EMPTY, 0 } } }, { 5 * UPPER, { { EMPTY, 0 } } } })) &&
					!book.load(make_book(1, { { UPPER + 9, { { EMPTY, 0 } } }, { UPPER + 5, { { EMPTY, 0 } } } })) &&
					!book.load(make_book(1, { { UPPER + 5, { { EMPTY, 0 } } }, { UPPER + 5, { { EMPTY, 0 } } } })),
			"opening book: rejects unsorted hashes");
	check(book.position_count() == 3 && book.find(board_of(START), 3).size() == 2,
			"opening book: keeps the loaded book when loading fails");
}

} // namespace

void run_opening_book_tests() {
	test_find();
	test_find_key();
	test_rejects_invalid_data();
}
