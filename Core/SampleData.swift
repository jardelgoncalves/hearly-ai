enum SampleData {
    static let frontend = [
        Turn(
            question: "How do you approach a new project?",
            translation: "Como você começa um projeto novo?",
            natural: [
                "I start by asking who will use it and what they need. Then I build a small prototype to test the idea.",
                "I like to understand the problem first. Then I sketch a simple solution and get feedback early."
            ],
            short: ["I talk to users first, then test a small prototype.", "First I clarify the goal. Then I test the idea."],
            notes: ["• Understand user needs\n• Build a small prototype\n• Test the idea", "• Define the goal\n• Sketch a solution\n• Get feedback"]
        ),
        Turn(
            question: "Can you give me a recent example?",
            translation: "Pode me dar um exemplo recente?",
            natural: [
                "I worked on a checkout page. We simplified the shipping form and tested it with the support team.",
                "Our support team helped us spot a confusing step in checkout. I made the shipping form easier to follow."
            ],
            short: ["I simplified a shipping form and tested it with support.", "We made the checkout form easier to use."],
            notes: ["• Checkout page\n• Shorter shipping form\n• Feedback from support", "• Confusing checkout step\n• Simplify the form\n• Test the change"]
        ),
        Turn(
            question: "How much did conversion improve?",
            translation: "Quanto a conversão melhorou?",
            natural: [
                "I don’t have a verified number to share. I can walk you through what we changed and how we tested it.",
                "I’d need to check the numbers first. What I can explain is how we tested the new form."
            ],
            short: ["I’d need to check the numbers first.", "I don’t have the exact figure with me."],
            notes: ["• No confirmed figure\n• Explain the change\n• Describe the test", "• Verify the data first\n• Offer to explain the test"]
        )
    ]

    static let teamwork = [
        Turn(
            question: "How do you handle a disagreement?",
            translation: "Como você lida com uma discordância?",
            natural: [
                "I listen first and ask what matters most to the other person. Then we look for a solution we can both support.",
                "I start with what we agree on. Then I suggest a small test to compare our ideas."
            ],
            short: ["I listen first and look for common ground.", "I suggest testing both ideas together."],
            notes: ["• Listen first\n• Find common ground\n• Agree on a next step", "• Clarify the goal\n• Compare ideas\n• Test together"]
        ),
        Turn(
            question: "What if you still disagree?",
            translation: "E se vocês ainda discordarem?",
            natural: [
                "I’d write down the trade-offs and ask the team lead to help us decide. Then I’d support the decision.",
                "I’d ask a teammate for another perspective and agree on a deadline for making the decision."
            ],
            short: ["I’d ask the team lead to help us decide.", "I’d ask for another perspective."],
            notes: ["• Compare trade-offs\n• Ask the team lead\n• Support the decision", "• Ask a teammate\n• Set a deadline"]
        )
    ]
}
