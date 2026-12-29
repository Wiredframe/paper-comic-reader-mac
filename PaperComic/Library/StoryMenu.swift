//
//  StoryMenu.swift
//  Paper Comic Reader
//
//  Which story of its comic a bookmark belongs to, picked from a submenu. ComicInfo puts no page
//  numbers on a story, so only the person reading can say. The iOS app's story picker as a Mac
//  menu: a suggestion from the neighbouring bookmarks, the comic's index, the names typed by hand
//  for this comic, and "New Story…".
//

import SwiftUI
import SwiftData

struct StoryMenu: View {
	let bookmark: Bookmark
	/// Asks the screen for the name of a new story (see `storyNamePrompt`); a menu can't hold a field.
	let onNewStory: () -> Void

	@Environment(\.modelContext) private var context

	var body: some View {
		let stories = bookmark.book?.stories ?? []
		let customTitles = bookmark.book?.customStoryTitles ?? []
		let selected = bookmark.resolvedStoryIndex()
		Menu(bookmark.hasStory ? "Change Story" : "Assign to Story") {
			if let suggestion = bookmark.suggestedStory() {
				Button("Suggested: \(suggestion.title)") { commit { bookmark.assign(suggestion) } }
				Divider()
			}
			choice(Text("No Story"), isSelected: !bookmark.hasStory) { bookmark.clearStory() }
			if !stories.isEmpty {
				Divider()
				// By offset, never by `ComicStory.number`, which a tagger can repeat.
				ForEach(Array(stories.enumerated()), id: \.offset) { index, story in
					choice(Text(verbatim: "\(story.number). \(story.title)"), isSelected: index == selected) {
						bookmark.assignStory(at: index)
					}
				}
			}
			if !customTitles.isEmpty {
				Divider()
				ForEach(customTitles, id: \.self) { title in
					choice(Text(verbatim: title), isSelected: selected == nil && bookmark.storyLabel == title) {
						bookmark.assignCustomStory(title)
					}
				}
			}
			Divider()
			Button("New Story…", action: onNewStory)
		}
	}

	private func choice(_ title: Text, isSelected: Bool, _ change: @escaping () -> Void) -> some View {
		Toggle(isOn: Binding(get: { isSelected }, set: { _ in commit(change) })) { title }
	}

	private func commit(_ change: () -> Void) {
		change()
		try? context.save()
	}
}

extension View {
	/// Asks for a new story's name while `bookmark` is set, and assigns the bookmark to it.
	func storyNamePrompt(for bookmark: Binding<Bookmark?>) -> some View {
		modifier(StoryNamePrompt(bookmark: bookmark))
	}
}

private struct StoryNamePrompt: ViewModifier {
	@Binding var bookmark: Bookmark?
	@Environment(\.modelContext) private var context
	@State private var name = ""

	func body(content: Content) -> some View {
		content.alert("New Story", isPresented: Binding(get: { bookmark != nil },
														set: { if !$0 { bookmark = nil } }),
					  presenting: bookmark) { mark in
			TextField("Story Name", text: $name)
			Button("Save") {
				// An empty name does nothing, rather than clearing the story it has.
				if name.nonEmpty != nil, !mark.isDeleted {
					mark.assignCustomStory(name)
					try? context.save()
				}
				name = ""
			}
			Button("Cancel", role: .cancel) { name = "" }
		} message: { mark in
			Text(verbatim: "\(mark.book?.displayTitle ?? "") · \(mark.pageLabel)")
		}
	}
}
