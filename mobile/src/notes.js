// Flirty food notifications. The phone shows them itself, so nothing is sent over the internet.

export const WITH_MEAL = [
  ["{meal} is ready for a date 💚", "Are you? Wear something stretchy."],
  ["Roses are red, violets are blue 🌹", "{meal} is on the plan, and it's all about you."],
  ["You + {meal} = ❤️", "We checked the maths twice."],
  ["Someone's thinking about you 👀", "It's {meal}. It's been thinking about you all day."],
  ["Is it hot in here? 🔥", "Or is that just {meal} waiting for you?"],
  ["Don't leave {meal} on read 💬", "It got all dressed up for you."],
  ["We found your perfect match 💘", "{meal}. Great personality, amazing taste."],
  ["Candle? Check. Music? Check. 🕯️", "{meal}? Only missing you."],
  ["Swipe right on {meal} 😍", "No small talk. Just good taste."],
  ["You had us at hello 🥰", "{meal} had us at the first bite."],
  ["{meal} asked about you 🙈", "We said you're on your way. Don't make us liars."],
  ["Butterflies in your stomach? 🦋", "Could be love. Could be hunger. {meal} fixes both."],
  ["This is getting serious 💍", "{meal} wants to meet your plate."],
  ["Forget your ex 💅", "{meal} would never leave you hungry."],
  ["Good things come to those who eat 😌", "{meal} is coming to you."],
  ["Hey gorgeous 😘", "We were talking to {meal}, but you can listen."],
  ["{meal} just updated its status 💑", "In a relationship. With you."],
  ["Love at first bite? 💚", "{meal} believes in it."],
  ["Stop scrolling, start flirting 📱", "{meal} is right here."],
  ["You deserve something hot 🌶️", "{meal} volunteers."],
  ["Knock knock 🚪", "{meal}. With feelings."],
  ["No strings attached 🎻", "Just you, {meal} and a spoon."],
  ["You're the salt to our {meal} 🧂", "Nothing works without you."],
  ["Plot twist 🎬", "The love of your life was {meal} all along."],
  ["Missing someone? 💌", "{meal} misses you more."],
  ["Our love language is food 🥹", "Today it says {meal}."],
  ["{meal} is blushing 😳", "You looked at it for a second too long."],
  ["Hold hands or hold a plate? 🤝", "{meal} says plate. Then hands."],
];

export const WITHOUT_MEAL = [
  ["Your plate looks lonely 🥺", "Pick a meal and play matchmaker."],
  ["No plans tonight? 😏", "Your meals are all free. And delicious."],
  ["We need to talk 💔", "About your empty meal plan. It's not you, it's hunger."],
  ["Hey you 👋", "Yes, you, the cute one who hasn't planned a meal."],
  ["Paneer is single 💚", "Just saying. You two would look good together."],
  ["Your stomach called 📞", "It said, and we quote, “I miss us.”"],
  ["Be honest 👀", "When did someone last make you dal with love?"],
  ["Blind date? 🙈", "Tap Auto-fill. We have great taste."],
  ["We cooked up a crush on you 😳", "Now pick something to eat."],
  ["Air isn't a meal, darling 💨", "Let us find you something with flavour."],
  ["You're a snack 😏", "But you still need one."],
  ["Netflix is ready. You're ready. 🍿", "Your plate isn't."],
];

export const MISSING_YOU = [
  ["It's been a while 🥺", "We still save you a seat at the table."],
  ["Was it something we cooked? 💔", "Come back. We'll plan something nice."],
];

/**
 * upcoming: [{at: Date, title: meal or null}], the four meals of each day in order.
 * Returns [{at, title, text}] with the same message for a meal every time it's worked out again.
 */
export function loveNotes(upcoming, now = new Date()) {
  // Half an hour before the meal, but never before 8 in the morning
  const sendAt = at => Math.max(at.getTime() - 30 * 60000, new Date(at.getFullYear(), at.getMonth(), at.getDate(), 8).getTime());
  const notes = upcoming.map(({ at, title }, i) => {
    const lines = title ? WITH_MEAL : WITHOUT_MEAL;
    const day = Math.floor((at - at.getTimezoneOffset() * 60000) / 86400000);
    const [head, text] = lines[(day * 4 + i % 4) % lines.length];
    const fill = line => line.replace("{meal}", () => title);
    return { at: sendAt(at), title: fill(head), text: fill(text) };
  }).filter(note => note.at > now.getTime());

  // The schedule is renewed whenever the app is used, so these only come after days without it
  const last = upcoming.length ? sendAt(upcoming[upcoming.length - 1].at) : now.getTime();
  MISSING_YOU.forEach(([title, text], i) => notes.push({ at: last + (2 + i * 5) * 86400000, title, text }));
  return notes;
}
