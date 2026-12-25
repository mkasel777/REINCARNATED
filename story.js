// The script. Edit words here; game.js handles how they look and move.
//
// say:     one beat of text, player clicks to continue
// silence: empty black screen, in milliseconds
// choice:  id is remembered in GAME.state; morality is added to GAME.morality
// title:   title card
window.STORY = [
  { say: "You’ve been sleeping for a long time." },
  { say: "Metaphorically, of course." },
  { say: "People always say over-used metaphors when they’re trying to be deep. I always end up thinking, “You lack literacy.”" },
  { say: "But that’s just my opinion. The objectively correct one. Since I’m... you know." },

  { silence: 2600 },

  { say: "But you have, in fact, lived your entire life with your eyes closed." },
  { say: "You grew up with mediocre parents. Mediocre siblings. A mediocre high school. Perhaps, a college, if you were lucky..." },
  { say: "And got a mediocre job." },
  { say: "Do you ever wish you were something more?" },
  { say: "Do you ever regret your life?" },
  {
    say: "If you could go back, 5, 10, years, would you? Would you change the way you acted?",
    choice: {
      id: "regrets",
      options: [
        {
          label: "Yes", value: "yes", morality: 0,
          then: [
            { say: "Of course you would. Who wouldn’t?" },
            { say: "We’ve all messed up. Some more than others." },
          ],
        },
        {
          label: "No", value: "no", morality: 0,
          then: [
            { say: "You’re lucky." },
            { say: "It’s easy to say you wouldn’t have changed a thing when you’re happy with how things have ended up." },
          ],
        },
      ],
    },
  },

  { say: "Now. Imagine if you died." },
  { say: "Would you scream into the void and beg to come back?" },
  { say: "Or, would you accept it’s your time?" },
  { say: "So wake up. You only get one life." },
  { say: "...Unless you ask for another." },

  { silence: 1400 },
  { title: "REINCARNATED" },
];
