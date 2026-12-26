// The script. Edit words here; game.js handles how they look and move.
//
// say:     one beat of text, player clicks to continue
// silence: empty black screen, in milliseconds
// choice:  id is remembered in GAME.state; morality is added to GAME.morality
// title:   title card
// chapter: starts a new heading in the Skip to page of the Options menu, top right
window.STORY = [
  { chapter: "Intro", say: "You’ve been sleeping for a long time." },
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
    chapter: "Would you go back?",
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

  { chapter: "Imagine if you died", say: "Now. Imagine if you died." },
  { say: "Would you scream into the void and beg to come back?" },
  { say: "Or, would you accept it’s your time?" },
  { say: "So wake up. You only get one life." },
  { say: "...Unless you ask for another." },

  { silence: 1400 },
  { chapter: "Title", title: "REINCARNATED" },

  // INT. TOWN HALL - SUNRISE
  // cam: a camera move from hall.js. text: words on screen with no speaker.
  // shake: true jolts the view as the line starts.
  { chapter: "Town hall: waking up", act: "wake", cam: "wake", ms: 6200 },
  { act: "footsteps", ms: 4600 },
  { who: "IRIS", line: "Uhm...", how: "thinking" },
  { who: "IRIS", line: "What the hell?", how: "thinking" },
  { text: "Every color imaginable beams down at you." },
  { who: "IRIS", line: "Am I dreaming or something?", how: "thinking" },
  { chapter: "Town hall: the stranger", who: "AERO", line: "We’re all waiting on you.", how: "off screen", shake: true },
  { who: "IRIS", line: "...What?", cam: "stir" },
  { who: "AERO", line: "God said you were the last one to arrive.", how: "off screen" },
  { who: "IRIS", line: "Is this a new dead guy? Who does he think he is?", how: "thinking", cam: "lookForHim" },
  { who: "IRIS", line: "No one’s waiting on me, man. I’ve been here for 20 years.", how: "speaking" },
  { text: "He sighs." },
  { who: "AERO", line: "You’re not in whatever district you’re in anymore." },
  { text: "He grabs your hand and inspects it.", cam: "handTaken" },
  { who: "AERO", line: "Holy mother of- you’re in 77?", cam: "lookUpAtHim" },
  { who: "IRIS", line: "Hate to break it to you. So are you." },
  { text: "He groans." },
  { chapter: "Town hall: on your feet", text: "Before you can say anything else, the man jolts you up to your feet.", cam: "pulledUp", shake: true },
  { text: "You look him up and down.", cam: "lookHimOver" },
  { who: "IRIS", line: "You lived a long life, huh?" },
  { who: "AERO", line: "I’m 44.", how: "disappointed" },
  { who: "IRIS", line: "Oh my god.", how: "hushed" },
  { who: "AERO", line: "And..." },
  { chapter: "Town hall: District 05", text: "He flashes his hand at you. On the dorsal, it says clearly.", cam: "lookAtHisHand" },
  { text: "District 05." },
  { who: "IRIS", line: "...How?", how: "dumbfounded" },
  { who: "AERO", line: "You couldn’t tell by the lights? The windows? You’re not in 77.", cam: "lookAtWindows" },
  { who: "IRIS", line: "What an attitude.", how: "thinking", cam: "lookAtHim" },
  { who: "IRIS", line: "Forgive me. 20 years in the afterlife makes me averse to change.", how: "sarcastic" },
  { who: "AERO", line: "Only 20? You died in 2006...? No wonder you’re in 77.", how: "judging" },
  { who: "IRIS", line: "Hey- I know many Babylonians, alright? I heard 05 only has folks from the middle ages." },
  { who: "IRIS", line: "Does your district have folks from Before Christ?" },
  { who: "AERO", line: "I’m not talking to someone who still believes in “Before Christ.”" },
  { chapter: "Town hall: follow him", who: "AERO", line: "Now, follow." },
  { text: "He begins to walk away.", cam: "turnToDoor" },
  { who: "IRIS", line: "So rude.", how: "thinking" },
  { act: "fadeOut", cam: "follow", ms: 8000 },
];

// Name shown on the text box. Iris has not met Aero yet, so he has no name here.
window.NAMES = { IRIS: "Iris", AERO: "???" };
