//
//  SeriesCell.swift
//  Paper Comic Reader
//
//  A series in the library grid when it is grouped by series: its first cover on a pile, and what
//  the inspector shows while such a pile is selected.
//

import SwiftUI

/// Sized like a `CoverCell`, so the rows stay even.
struct SeriesCell: View {
	let stack: SeriesStack
	let width: CGFloat
	let isSelected: Bool
	let onSelect: () -> Void
	let onOpen: () -> Void

	@State private var isHovered = false

	private let shape = RoundedRectangle(cornerRadius: LibraryMetrics.coverRadius, style: .continuous)

	var body: some View {
		VStack(alignment: .leading, spacing: 6) {
			CoverImage(url: stack.books[0].coverURL, maxPixel: width * 2)
				.frame(width: width, height: width / stack.books[0].gridAspect)
				.clipShape(shape)
				.overlay(shape.strokeBorder(Color.accentColor, lineWidth: isSelected ? 3 : 0))
				// The same shape-cast shadow as a CoverCell.
				.background(shape.fill(Color(nsColor: .controlBackgroundColor))
					.shadow(color: .black.opacity(isHovered ? 0.28 : 0.18), radius: isHovered ? 8 : 3, y: isHovered ? 4 : 1.5))
				// The pile peeks out above the cover, into the row gap, so it costs no height.
				.background { pileCard(inset: 6, lift: 5) }
				.background { pileCard(inset: 13, lift: 10) }
				.scaleEffect(isHovered ? 1.02 : 1)
				.animation(.easeOut(duration: 0.12), value: isHovered)

			Text(stack.name)
				.font(.system(size: 12, weight: .medium))
				.foregroundStyle(isSelected ? Color.accentColor : Color.primary)
				.lineLimit(1)
			SeriesCaption(stack: stack)
				.font(.system(size: 11))
				.foregroundStyle(.secondary)
				.lineLimit(1)
			// Stands in for a CoverCell's progress line.
			Color.clear.frame(height: 3)
		}
		.frame(width: width)
		.overlay { CellMouse(onSelect: onSelect, onOpen: onOpen, onHover: { isHovered = $0 }) }
		.accessibilityElement(children: .combine)
		.accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
		.accessibilityAction(.default, onOpen)
	}

	private func pileCard(inset: CGFloat, lift: CGFloat) -> some View {
		shape.fill(Color(nsColor: .controlBackgroundColor))
			.overlay(shape.fill(Color.primary.opacity(0.08)))
			.overlay(shape.strokeBorder(Color.primary.opacity(0.2), lineWidth: 1))
			.padding(.horizontal, inset)
			.offset(y: -lift)
	}
}

/// The inspector for a selected series.
struct SeriesDetailPane: View {
	let stack: SeriesStack
	let onOpen: () -> Void

	var body: some View {
		VStack(spacing: 0) {
			ScrollView {
				VStack(spacing: 6) {
					CoverImage(url: stack.books[0].coverURL, maxPixel: 500)
						.frame(width: 170, height: 170 / stack.books[0].gridAspect)
						.clipShape(RoundedRectangle(cornerRadius: LibraryMetrics.coverRadius, style: .continuous))
						.shadow(color: .black.opacity(0.3), radius: 6, y: 3)
						.padding(.bottom, 10)
					Text(stack.name).font(.title3).bold().multilineTextAlignment(.center)
					SeriesCaption(stack: stack).foregroundStyle(.secondary)
				}
				.frame(maxWidth: .infinity)
				.padding(16)
			}
			Divider()
			HStack {
				Button("Open", action: onOpen).keyboardShortcut(.defaultAction)
				Spacer()
			}
			.padding(12)
		}
	}
}

/// "12 comics", with a check once all of them are read.
private struct SeriesCaption: View {
	let stack: SeriesStack

	var body: some View {
		HStack(spacing: 4) {
			Text("\(stack.books.count) comics")
			if stack.books.allSatisfy(\.isRead) {
				Image(systemName: "checkmark").accessibilityLabel("Read")
			}
		}
	}
}
