#pragma once

#include "board_state.hpp"
#include "shogi_utils.hpp"
#include <cstddef>
#include <cstdint>
#include <span>
#include <vector>

struct BookMove {
	Shogi::Move move;
	int score; // from the side to move
};

class OpeningBook {
public:
	// Returns false and keeps the loaded book when the data is not a valid book.
	[[nodiscard]] bool load(std::span<const uint8_t> data);
	[[nodiscard]] int position_count() const;
	// Moves in book order. Returns nothing when any stored move is not legal on the board.
	[[nodiscard]] std::vector<BookMove> find(BoardState board, int count) const;

private:
	// The key of a position is the upper 48 bits of its Zobrist hash.
	std::vector<uint32_t> key_highs_;
	std::vector<uint16_t> key_lows_;
	std::vector<uint16_t> moves_;
	std::vector<int16_t> scores_;
	size_t moves_per_position_ = 0;
};
