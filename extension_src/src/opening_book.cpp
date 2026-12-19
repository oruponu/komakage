#include "opening_book.hpp"
#include <algorithm>
#include <cstring>
#include <functional>
#include <utility>

using Shogi::Coord;
using Shogi::Move;

namespace {

constexpr size_t HEADER_SIZE = 12;
constexpr size_t MOVE_SIZE = 3;
constexpr uint8_t DROP_ORIGIN = Shogi::BOARD_SIZE;
constexpr uint8_t EMPTY_MOVE = 0xFF;
constexpr uint8_t PROMOTION_FLAG = 0x80;

Move decode_move(const uint8_t *bytes) {
	const bool is_drop = bytes[0] == DROP_ORIGIN;
	const Coord from = is_drop ? Coord(0, 0) : Coord::from_index(bytes[0]);
	const Coord to = Coord::from_index(bytes[1] & ~PROMOTION_FLAG);
	const bool is_promotion = (bytes[1] & PROMOTION_FLAG) != 0;
	return Move(from.col, from.row, to.col, to.row, static_cast<Shogi::PieceType>(bytes[2]), is_promotion, is_drop,
			false);
}

} // namespace

bool OpeningBook::load(std::span<const uint8_t> data) {
	if (data.size() < HEADER_SIZE || std::memcmp(data.data(), "RYBK", 4) != 0) {
		return false;
	}

	uint32_t position_count;
	uint32_t moves_per_position;
	std::memcpy(&position_count, data.data() + 4, sizeof(position_count));
	std::memcpy(&moves_per_position, data.data() + 8, sizeof(moves_per_position));

	const uint64_t body_size = data.size() - HEADER_SIZE;
	const uint64_t hashes_size = uint64_t{ position_count } * sizeof(uint64_t);
	if (moves_per_position == 0 || hashes_size > body_size) {
		return false;
	}
	// Divide moves_size instead of multiplying move_count by MOVE_SIZE, which could overflow.
	const uint64_t move_count = uint64_t{ position_count } * moves_per_position;
	const uint64_t moves_size = body_size - hashes_size;
	if (moves_size % MOVE_SIZE != 0 || moves_size / MOVE_SIZE != move_count) {
		return false;
	}

	std::vector<uint64_t> hashes(position_count);
	const uint8_t *body = data.data() + HEADER_SIZE;
	if (position_count > 0) {
		std::memcpy(hashes.data(), body, static_cast<size_t>(hashes_size));
	}
	if (std::ranges::adjacent_find(hashes, std::greater_equal{}) != hashes.end()) {
		return false;
	}

	hashes_ = std::move(hashes);
	moves_.assign(body + hashes_size, body + body_size);
	moves_per_position_ = moves_per_position;
	return true;
}

int OpeningBook::position_count() const {
	return static_cast<int>(hashes_.size());
}

std::vector<Move> OpeningBook::find(uint64_t hash, int count) const {
	std::vector<Move> result;
	const auto it = std::ranges::lower_bound(hashes_, hash);
	if (count <= 0 || it == hashes_.end() || *it != hash) {
		return result;
	}

	const size_t position = static_cast<size_t>(it - hashes_.begin());
	const size_t limit = std::min(moves_per_position_, static_cast<size_t>(count));
	const uint8_t *cursor = moves_.data() + position * moves_per_position_ * MOVE_SIZE;
	for (size_t i = 0; i < limit && *cursor != EMPTY_MOVE; ++i, cursor += MOVE_SIZE) {
		result.push_back(decode_move(cursor));
	}
	return result;
}
