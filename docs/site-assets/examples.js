// In-game samples from docs/encounter-writing. The two speech lines use the matching tease/play intents.
/* Source IDs
{
  "before": {
    "open": "before.suggest.free.sender.Adventurer",
    "choices": [
      {
        "reply": "before.yes.free.recipient.Entertainer",
        "close": "before.ack.free.sender.Adventurer"
      },
      {
        "reply": "before.later.free.recipient.Entertainer",
        "close": "before.ack_later.free.sender.Adventurer"
      },
      {
        "reply": "before.no.free.recipient.Entertainer",
        "close": "before.ack_no.free.sender.Adventurer"
      }
    ]
  },
  "during": [
    "live.ask.vaginal_sex.target.Adventurer",
    "live.reply.vaginal_sex.actor.Entertainer"
  ],
  "after": {
    "open": "after.send.bed_mounted.target.Adventurer",
    "choices": [
      {
        "reply": "mutual.praise.vaginal_sex.actor.Entertainer",
        "close": "mutual.ack_praise.free.sender.Adventurer"
      },
      {
        "reply": "mutual.tease.vaginal_sex.actor.Entertainer",
        "close": "mutual.ack_tease.free.sender.Adventurer"
      },
      {
        "reply": "mutual.challenge.vaginal_sex.actor.Entertainer",
        "close": "mutual.ack_challenge.free.sender.Adventurer"
      }
    ]
  },
  "memories": [
    "log.bed_mounted.target.Adventurer",
    "log.bed_mounted.actor.Entertainer"
  ]
}
*/
// Each memory pair is ordered Xinyu, then Jaewoo.
const inGameExamples = {
  "en-US": {
    "before": {
      "open": "Fuck later? I'm up for trying something new!",
      "choices": [
        {
          "reply": "Yeah, I'm in! So much for playing it cool.",
          "close": "Oh fuck yes, I need this!"
        },
        {
          "reply": "Rain check. Behave till then.",
          "close": "Ha, okay! Catch me when you're up for it."
        },
        {
          "reply": "Nope. Nice try, though.",
          "close": "Ah well, had to try!"
        }
      ]
    },
    "during": [
      "You'd fuck me all day if you could.",
      "Yeah, my dick's a terrible liar."
    ],
    "after": {
      "open": "Holding you while I rode your cock got me so horny. I want more of that rush.",
      "choices": [
        {
          "reply": "Being inside you ruined my concentration for the day. You owe me a redo. Or two.",
          "close": "That's it. I'm ready to go again!"
        },
        {
          "reply": "Any chance of getting back inside you or am I gonna have to use my imagination?",
          "close": "Keep it up and I'll call your bluff."
        },
        {
          "reply": "One good fuck and you're thinking about me already? You're in trouble.",
          "close": "Oh, it's personal now. Hope you like losing."
        }
      ]
    },
    "memories": [
      "I got a rush from being on top. I straddled them and hugged them in bed as they entered me.",
      "They were on top in bed and kissed me as I entered them. I nearly smiled at how nervous I was."
    ]
  },
  "ja-JP": {
    "before": {
      "open": "あとでヤらない？新しいこと試したい！",
      "choices": [
        {
          "reply": "するする！…余裕あるフリするつもりだったのに",
          "close": "やった！もう我慢できない！"
        },
        {
          "reply": "また今度ね。それまでいい子にしてて",
          "close": "了解！その気になったら声かけて笑"
        },
        {
          "reply": "やだ。でもいい線いってたよ笑",
          "close": "ま、誘ってみなきゃわかんないしね！"
        }
      ]
    },
    "during": [
      "できるなら一日中私とヤってそうだね",
      "うん、俺のチンポは正直だからな"
    ],
    "after": {
      "open": "チンポに乗って抱きついたら、すごくムラムラした。あのぞくぞくする感じ、また味わいたい。",
      "choices": [
        {
          "reply": "中に入れたせいで今日一日集中できない。責任取ってもう一回。いや二回かな",
          "close": "よし、もう一回いける！"
        },
        {
          "reply": "また入れさせてもらえる？それとも想像だけで我慢しとく？",
          "close": "そこまで言うなら、今度ほんとにやってもらうからね！"
        },
        {
          "reply": "一回いいセックスしたらもう俺のこと考えてんの？こりゃ大変だね笑",
          "close": "あ、今ので本気になった。負けても泣かないでね"
        }
      ]
    },
    "memories": [
      "ベッドで相手にまたがり、挿入されながら相手を抱きしめた。自分が上にいることに胸が高鳴った。",
      "ベッドで私が挿入するとき、上に乗った相手がキスをしてくれた。緊張している自分がおかしくて笑いそうになった。"
    ]
  },
  "ko-KR": {
    "before": {
      "open": "이따 한 판 할래? 새로운 것도 해 보고 싶어!",
      "choices": [
        {
          "reply": "응, 할래! 쿨한 척하긴 글렀네.",
          "close": "아 씨, 그래! 진짜 하고 싶었어!"
        },
        {
          "reply": "다음에 하자. 그때까지 얌전히 있어.",
          "close": "하, 알았어! 그럴 기분이 들면 찾아와."
        },
        {
          "reply": "아니야. 시도는 좋았는데.",
          "close": "아, 뭐. 한 번 물어볼 만했잖아!"
        }
      ]
    },
    "during": [
      "할 수만 있다면 하루 종일 나한테 박을 것 같아.",
      "응, 내 좆은 거짓말 못 하거든."
    ],
    "after": {
      "open": "네 자지에 올라타서 널 꼭 안고 있으니까 확 달아오르더라. 또 그렇게 짜릿하고 싶어.",
      "choices": [
        {
          "reply": "네 안에 있었던 생각만 나서 집중이 안 되잖아. 다시 한 번 해 줘야겠어. 아니, 두 번.",
          "close": "됐다. 나 한 번 더 할 준비 됐어!"
        },
        {
          "reply": "또 네 안에 들어갈 수 있을까, 아니면 상상으로만 해야 돼?",
          "close": "계속 그래 봐. 진짜로 할 수 있는지 내가 확인하러 간다?"
        },
        {
          "reply": "한 번 잘하고 나니까 벌써 내 생각 나? 너 큰일 났네.",
          "close": "오, 나 지금 승부욕 확 올라왔어. 져도 울지 마."
        }
      ]
    },
    "memories": [
      "침대에서 상대 위에 올라타 삽입받으며 상대를 껴안았다. 내가 위에 있는 게 짜릿했다.",
      "침대에서 내 위에 올라탄 상대에게 삽입하는 동안 상대가 키스했다. 잔뜩 긴장한 내가 좀 우스워 웃을 뻔했다."
    ]
  },
  "ru-RU": {
    "before": {
      "open": "Потрахаемся позже? Хочу попробовать что-нибудь новое!",
      "choices": [
        {
          "reply": "Да, я за! Вот и вся моя выдержка…",
          "close": "О блядь, да, мне это нужно!"
        },
        {
          "reply": "Давай в другой раз. А пока веди себя хорошо.",
          "close": "Ха, ладно! Лови меня, когда захочешь."
        },
        {
          "reply": "Не-а. Но попытка неплохая.",
          "close": "Ну ладно, надо же было попробовать!"
        }
      ]
    },
    "during": [
      "Ты бы трахал меня весь день, если бы мог.",
      "Ага, мой хуй врать не умеет."
    ],
    "after": {
      "open": "Обнимать тебя, пока я скакала на твоём хуе, так меня завело. Хочу снова такое чувство.",
      "choices": [
        {
          "reply": "Побывал в тебе и до конца дня не могу сосредоточиться. С тебя повтор. Или два.",
          "close": "Всё. Хочу ещё раунд!"
        },
        {
          "reply": "Мне ещё светит оказаться в тебе или придётся довольствоваться фантазией?",
          "close": "Продолжишь, и я проверю, не блефуешь ли."
        },
        {
          "reply": "Один хороший трах, а ты уже обо мне думаешь? Ну всё, ты попалась.",
          "close": "О, теперь это личное. Надеюсь, тебе нравится проигрывать."
        }
      ]
    },
    "memories": [
      "В постели я сидела верхом на нём и обнимала его, пока он входил в меня. Меня так заводило, что я сверху.",
      "Она сидела на мне в постели и целовала меня, пока я входил в неё. Я едва не улыбнулся от того, как нервничал."
    ]
  },
  "zh-CN": {
    "before": {
      "open": "晚点做不做？想试点新花样！",
      "choices": [
        {
          "reply": "好啊，算我一个！这下也不用装矜持了。",
          "close": "啊操，就这个，我正想要！"
        },
        {
          "reply": "改天吧。这之前先老实点。",
          "close": "哈，好啊！你想了就来找我。"
        },
        {
          "reply": "不来。不过你还挺会撩。",
          "close": "哎，总得问问嘛！"
        }
      ]
    },
    "during": [
      "你恨不得能操我一整天。",
      "嗯，我这根鸡巴又不会说谎。"
    ],
    "after": {
      "open": "我一边抱着你，一边骑着你的鸡巴。兴奋坏了，还想再要那个刺激劲儿。",
      "choices": [
        {
          "reply": "好不容易想干点正事，又在想我在你里面的感觉。你得赔我一次。或者两次。",
          "close": "行，我已经准备好再来一回了！"
        },
        {
          "reply": "还有机会回到你里面吗？还是得靠我自己想象？",
          "close": "再说下去，我可要看看你是不是真敢。"
        },
        {
          "reply": "才爽快地干了一回，就开始惦记我啦？这下你惨了。",
          "close": "行，这下我可较真了。输了别哭啊。"
        }
      ]
    },
    "memories": [
      "我在床上跨坐着抱住对方，对方插入了我的阴道，在上面让我一阵兴奋。",
      "在床上，对方在我身上吻我，我插入了对方的阴道，自己居然紧张到那样，想想差点笑出来。"
    ]
  },
  "zh-TW": {
    "before": {
      "open": "晚點來打砲？我想玩點新的！",
      "choices": [
        {
          "reply": "好啊，我要！這下裝不了酷了。",
          "close": "幹，太好了！我真的好想要！"
        },
        {
          "reply": "這次先欠著。你給我乖乖等喔。",
          "close": "哈，好啊！你想要的時候再來找我。"
        },
        {
          "reply": "不要。不過滿會撩的嘛。",
          "close": "好吧，總要問一下嘛！"
        }
      ]
    },
    "during": [
      "可以的話，你一定想幹我一整天。",
      "嗯，我這根屌又不會說謊。"
    ],
    "after": {
      "open": "抱著你騎你的雞巴，弄得我好想要。真想再爽一次。",
      "choices": [
        {
          "reply": "想到插在妳裡面有多爽，我今天做什麼都分心。妳欠我一次。或兩次。",
          "close": "行，我已經準備好再來一次了！"
        },
        {
          "reply": "還有機會回到妳裡面嗎？還是得靠我自己想像？",
          "close": "再說下去，我可要看看你是不是真敢。"
        },
        {
          "reply": "才幹爽一次就開始想我了？妳慘了。",
          "close": "好啊，這下是動真格了。希望你輸得起。"
        }
      ]
    },
    "memories": [
      "在床上，我跨坐在對方身上，抱著對方，對方插入我的陰道，在上面讓我一陣興奮。",
      "在床上，對方在上面俯身吻我，我插入對方的陰道，自己居然緊張到那樣，想想差點笑出來。"
    ]
  }
};

// The game uses English for these locales. Display the notice with each preview.
const siteExamples = {
  "de-DE": {
    "before": {
      "open": "Später ficken? Ich hätt Lust, mal was Neues auszuprobieren!",
      "choices": [
        {
          "reply": "Ja, bin dabei! So viel zum Thema cool bleiben.",
          "close": "Oh, scheiße, ja! Genau das brauch ich!"
        },
        {
          "reply": "Verschieben wir’s. Bleib bis dahin schön brav.",
          "close": "Ha, okay! Meld dich, wenn du Lust hast."
        },
        {
          "reply": "Nö. War aber ein guter Versuch.",
          "close": "Na ja, versuchen musste ich’s ja!"
        }
      ]
    },
    "during": [
      "Du würdest mich den ganzen Tag ficken, wenn du könntest.",
      "Ja, mein Schwanz kann echt schlecht lügen."
    ],
    "after": {
      "open": "Dich so festzuhalten, während ich deinen Schwanz geritten hab, hat mich so geil gemacht. Diesen Kick will ich noch mal.",
      "choices": [
        {
          "reply": "Seit ich in dir war, krieg ich heute nichts mehr auf die Reihe. Du schuldest mir noch ’ne Runde. Oder zwei.",
          "close": "Na toll, jetzt will ich gleich noch mal!"
        },
        {
          "reply": "Darf ich noch mal in dich rein oder muss ich meine Fantasie spielen lassen?",
          "close": "Mach nur so weiter, dann will ich sehen, ob du nur große Töne spuckst."
        },
        {
          "reply": "Einmal gut gefickt und schon denkst du an mich? Jetzt hast du ein Problem.",
          "close": "Oh, jetzt wird’s persönlich. Hoffentlich kannst du gut verlieren."
        }
      ]
    },
    "memories": [
      "Was für ein Kick, oben zu sein! Im Bett saß ich rittlings auf ihm und hielt ihn im Arm, als er in mich eindrang.",
      "Sie saß im Bett auf mir und küsste mich, als ich in sie eindrang. Ich musste fast darüber grinsen, wie nervös ich war."
    ],
    "notice": "Diese Beispiele wurden für die Website übersetzt. Im Spiel siehst du die englische Version."
  },
  "nl-NL": {
    "before": {
      "open": "Straks neuken? Ik heb zin om iets nieuws te proberen!",
      "choices": [
        {
          "reply": "Ja, ik ben erbij! Tot zover mijn poging om cool te doen.",
          "close": "Fuck ja, dat heb ik echt nodig!"
        },
        {
          "reply": "Een andere keer. Wel braaf blijven tot die tijd.",
          "close": "Haha, oké! App me maar als je zin hebt."
        },
        {
          "reply": "Nee. Leuk geprobeerd, dat wel.",
          "close": "Ach, ik moest het toch proberen!"
        }
      ]
    },
    "during": [
      "Als je kon, zou je me de hele dag neuken.",
      "Ja, m’n lul kan echt niet liegen."
    ],
    "after": {
      "open": "Ik werd zo geil toen ik je vasthield terwijl ik op je pik reed. Die kick wil ik nog een keer.",
      "choices": [
        {
          "reply": "Sinds ik in je zat kan ik me nergens meer op concentreren. Ik krijg nog een rondje van je. Of twee.",
          "close": "Oké, ik ben er alweer klaar voor!"
        },
        {
          "reply": "Mag ik straks weer in je of moet ik het met m’n fantasie doen?",
          "close": "Ga zo door en ik kom kijken of je dat ook echt durft."
        },
        {
          "reply": "Eén keer lekker geneukt en je denkt nu al aan me? Dan heb je een probleem.",
          "close": "O, nu wordt het persoonlijk. Ik hoop dat je tegen je verlies kunt."
        }
      ]
    },
    "memories": [
      "Wat een kick om bovenop te zitten. Ik zat in bed schrijlings op hem en sloeg mijn armen om hem heen toen hij bij me naar binnen gleed.",
      "Ze zat in bed bovenop me en kuste me toen ik bij haar naar binnen gleed. Ik moest bijna lachen om hoe zenuwachtig ik was."
    ],
    "notice": "Deze voorbeelden zijn voor de website vertaald. In het spel zie je de Engelse versie."
  },
  "pl-PL": {
    "before": {
      "open": "Poruchamy się później? Mam ochotę spróbować czegoś nowego!",
      "choices": [
        {
          "reply": "Jasne, wchodzę w to! A miałem udawać, że mi nie zależy.",
          "close": "O kurwa, tak! Tego mi trzeba!"
        },
        {
          "reply": "Innym razem. Tylko bądź do tego czasu grzeczna.",
          "close": "Ha, dobra! Daj znać, jak ci się zachce."
        },
        {
          "reply": "Nie. Ale plus za próbę.",
          "close": "No cóż, musiałam spróbować!"
        }
      ]
    },
    "during": [
      "Jakbyś mógł, ruchałbyś mnie cały dzień.",
      "No, mój kutas kiepsko kłamie."
    ],
    "after": {
      "open": "Obejmowałam cię i ujeżdżałam twojego kutasa… Ależ mnie to podnieciło. Chcę jeszcze raz poczuć ten dreszcz.",
      "choices": [
        {
          "reply": "Odkąd byłem w tobie, nie mogę się dziś na niczym skupić. Wisisz mi powtórkę. Albo dwie.",
          "close": "No i już jestem gotowa na kolejną rundę!"
        },
        {
          "reply": "Mam szansę znowu w ciebie wejść czy muszę zdać się na wyobraźnię?",
          "close": "Gadaj tak dalej, a sprawdzę, czy tylko się przechwalasz."
        },
        {
          "reply": "Raz cię porządnie przeleciałem, a ty już o mnie myślisz? No to masz problem.",
          "close": "O, teraz to już sprawa osobista. Mam nadzieję, że umiesz przegrywać."
        }
      ]
    },
    "memories": [
      "Bycie na górze dało mi niezłego kopa. W łóżku usiadłam na nim okrakiem i objęłam go, kiedy we mnie wszedł.",
      "W łóżku była na górze i pocałowała mnie, kiedy w nią wszedłem. Prawie się uśmiechnąłem na myśl o tym, jak bardzo się denerwowałem."
    ],
    "notice": "Te przykłady przetłumaczyliśmy na potrzeby strony. W grze zobaczysz wersję angielską."
  },
  "fr-FR": {
    "before": {
      "open": "On baise tout à l’heure ? J’ai envie d’essayer un truc nouveau !",
      "choices": [
        {
          "reply": "Carrément ! Et moi qui voulais faire le mec détaché…",
          "close": "Putain, oui ! J’en ai trop besoin !"
        },
        {
          "reply": "On se garde ça pour une autre fois ? D’ici là, sois sage.",
          "close": "Haha, ça marche ! Fais-moi signe quand t’auras envie."
        },
        {
          "reply": "Nan. Bien tenté, quand même.",
          "close": "Tant pis, fallait bien tenter le coup !"
        }
      ]
    },
    "during": [
      "Tu me baiserais toute la journée si tu pouvais.",
      "Ouais, ma bite sait pas mentir."
    ],
    "after": {
      "open": "Te serrer contre moi à califourchon sur ta queue, ça m’a tellement excitée. J’ai envie de ressentir ça encore.",
      "choices": [
        {
          "reply": "Je repense à ma queue en toi, impossible de me concentrer aujourd’hui. Tu me dois un autre round. Ou deux.",
          "close": "Ça y est, je suis prête à remettre ça !"
        },
        {
          "reply": "J’ai une chance de me retrouver en toi ou va falloir que je fasse marcher mon imagination ?",
          "close": "Continue comme ça et on va voir si tu bluffes."
        },
        {
          "reply": "Un bon coup de bite et tu penses déjà à moi ? T’es mal barrée.",
          "close": "Ah, tu veux jouer à ça ? J’espère que t’aimes perdre."
        }
      ]
    },
    "memories": [
      "Quel frisson d’être dessus ! Au lit, je me suis mise à califourchon sur lui et je l’ai serré contre moi pendant qu’il me pénétrait.",
      "Au lit, elle était sur moi et m’a embrassé au moment où je la pénétrais. J’ai failli sourire en me rendant compte à quel point j’étais nerveux."
    ],
    "notice": "Ces exemples sont traduits pour le site. En jeu, vous les verrez en anglais."
  },
  "es-ES": {
    "before": {
      "open": "¿Follamos luego? ¡Me apetece probar algo nuevo!",
      "choices": [
        {
          "reply": "¡Sí, me apunto! Y yo que iba a hacerme el interesante…",
          "close": "¡Joder, sí! ¡Qué falta me hace!"
        },
        {
          "reply": "Mejor otro día. Pórtate bien hasta entonces.",
          "close": "Jajaja, ¡vale! Avísame cuando te apetezca."
        },
        {
          "reply": "Va a ser que no. Buen intento.",
          "close": "¡Por intentarlo que no quede!"
        }
      ]
    },
    "during": [
      "Si pudieras, me follarías todo el día.",
      "Sí, a mi polla se le da fatal mentir."
    ],
    "after": {
      "open": "Me puso tan cachonda abrazarte mientras cabalgaba tu polla… Quiero volver a sentir ese subidón.",
      "choices": [
        {
          "reply": "Desde que estuve dentro de ti no hay quien se concentre. Me debes otro polvo. O dos.",
          "close": "¡Ya está, ya me apetece repetir!"
        },
        {
          "reply": "¿Hay alguna posibilidad de volver a metértela o voy a tener que echarle imaginación?",
          "close": "Tú sigue, que ya veremos si vas de farol."
        },
        {
          "reply": "¿Un buen polvo y ya estás pensando en mí? La llevas clara.",
          "close": "Ah, ¿sí? Ahora ya es personal. Espero que te guste perder."
        }
      ]
    },
    "memories": [
      "Estar encima me dio un subidón. En la cama, me puse a horcajadas sobre él y lo abracé mientras me penetraba.",
      "En la cama, ella estaba encima de mí y me besó mientras la penetraba. Casi se me escapó una sonrisa al darme cuenta de lo nervioso que estaba."
    ],
    "notice": "Estos ejemplos se han traducido para la web. En el juego los verás en inglés."
  },
  "it-IT": {
    "before": {
      "open": "Scopiamo dopo? Ho voglia di provare qualcosa di nuovo!",
      "choices": [
        {
          "reply": "Sì, ci sto! E io che volevo fare il distaccato…",
          "close": "Cazzo, sì! Ne ho proprio bisogno!"
        },
        {
          "reply": "Facciamo un’altra volta. Fai la brava nel frattempo.",
          "close": "Ahah, va bene! Fatti vivo quando ti va."
        },
        {
          "reply": "No, però bel tentativo.",
          "close": "Eh, dovevo provarci!"
        }
      ]
    },
    "during": [
      "Mi scoperesti tutto il giorno se potessi.",
      "Sì, il mio cazzo non sa mentire."
    ],
    "after": {
      "open": "Stringerti forte mentre ti cavalcavo con il tuo cazzo dentro mi ha fatta arrapare da morire. Voglio riprovare quel brivido.",
      "choices": [
        {
          "reply": "Dopo essere stato dentro di te, oggi non riesco più a concentrarmi. Mi devi un altro round. O due.",
          "close": "Ecco, sono già pronta per il bis!"
        },
        {
          "reply": "Ho qualche speranza di rimettertelo dentro o mi tocca usare la fantasia?",
          "close": "Continua così e vediamo se fai solo il gradasso."
        },
        {
          "reply": "Una bella scopata e già mi pensi? Sei nei guai.",
          "close": "Ah, adesso la prendo sul personale. Spero ti piaccia perdere."
        }
      ]
    },
    "memories": [
      "Che brivido stare sopra! A letto mi sono messa a cavalcioni su di lui e l’ho stretto a me mentre mi penetrava.",
      "A letto era sopra di me e mi ha baciato mentre la penetravo. Mi è quasi venuto da sorridere al pensiero di quanto fossi nervoso."
    ],
    "notice": "Questi esempi sono stati tradotti per il sito. Nel gioco li vedrai in inglese."
  },
  "pt-BR": {
    "before": {
      "open": "Bora foder mais tarde? Tô a fim de tentar uma coisa nova!",
      "choices": [
        {
          "reply": "Bora! E eu aqui tentando me fazer de difícil.",
          "close": "Porra, sim! Tô precisando disso!"
        },
        {
          "reply": "Fica pra outra hora. Se comporta até lá, hein.",
          "close": "Ha, tá bom! Me chama quando der vontade."
        },
        {
          "reply": "Não vai rolar. Mas valeu a tentativa.",
          "close": "Ah, tinha que tentar, né!"
        }
      ]
    },
    "during": [
      "Se pudesse, você me fodia o dia inteiro.",
      "É, meu pau não sabe mentir."
    ],
    "after": {
      "open": "Que tesão te abraçar enquanto eu cavalgava no teu pau. Quero sentir aquilo de novo.",
      "choices": [
        {
          "reply": "Depois de sentir meu pau dentro de você, não consegui me concentrar o dia todo. Tá me devendo uma revanche. Ou duas.",
          "close": "Então vem! Já tô pronta pra outra!"
        },
        {
          "reply": "Vai dar pra eu meter em você de novo ou vou ter que ficar só na imaginação?",
          "close": "Continua assim que eu vou pagar pra ver."
        },
        {
          "reply": "Uma foda boa e já tá aí pensando em mim? Agora você tá ferrada.",
          "close": "Ah, agora é pessoal. Espero que goste de perder."
        }
      ]
    },
    "memories": [
      "Que frio na barriga deu ficar por cima. Na cama, montei nele e o abracei enquanto ele me penetrava.",
      "Na cama, ela estava por cima e me beijou enquanto eu a penetrava. Quase ri de tão nervoso que eu estava."
    ],
    "notice": "Estes exemplos foram traduzidos para o site. No jogo, você vai ver a versão em inglês."
  },
  "pt-PT": {
    "before": {
      "open": "Vamos foder mais logo? Apetece-me experimentar uma coisa nova!",
      "choices": [
        {
          "reply": "Vamos! E eu a tentar armar-me em difícil.",
          "close": "Foda-se, sim! Estou mesmo a precisar!"
        },
        {
          "reply": "Fica para outra altura. Porta-te bem até lá.",
          "close": "Ahah, está bem! Diz qualquer coisa quando te apetecer."
        },
        {
          "reply": "Não. Mas foi uma boa tentativa.",
          "close": "Olha, tinha de tentar!"
        }
      ]
    },
    "during": [
      "Se pudesses, fodias-me o dia todo.",
      "Pois, o meu caralho não sabe mentir."
    ],
    "after": {
      "open": "Fiquei cheia de tesão a cavalgar o teu caralho agarrada a ti. Quero voltar a sentir aquilo.",
      "choices": [
        {
          "reply": "Depois de estar dentro de ti, passei o dia sem me conseguir concentrar. Deves-me uma segunda volta. Ou duas.",
          "close": "É já! Estou pronta para outra!"
        },
        {
          "reply": "Posso voltar a metê-lo em ti ou vou ter de usar a imaginação?",
          "close": "Continua a falar assim e vou ver se tens coragem."
        },
        {
          "reply": "Uma boa queca e já estás a pensar em mim? Estás tramada.",
          "close": "Ai é? Agora levo isto a peito. Espero que gostes de perder."
        }
      ]
    },
    "memories": [
      "Foi uma adrenalina ficar por cima. Na cama, pus-me a cavalo nele e abracei-o enquanto me penetrava.",
      "Na cama, ela estava por cima de mim e beijou-me enquanto eu a penetrava. Quase me ri de tão nervoso que estava."
    ],
    "notice": "Estes exemplos foram traduzidos para o site. No jogo, vais ver a versão em inglês."
  },
  "tr-TR": {
    "before": {
      "open": "Sonra sikişelim mi? Yeni bir şeyler deneyesim var!",
      "choices": [
        {
          "reply": "Olur! Hani ağırdan alacaktım güya.",
          "close": "Oh be, evet! Buna çok ihtiyacım var!"
        },
        {
          "reply": "Başka sefere. O zamana kadar uslu dur.",
          "close": "Haha, tamam! Canın çekince yaz."
        },
        {
          "reply": "Yok. Ama iyi denemeydi.",
          "close": "Eh, şansımı denemeden olmazdı!"
        }
      ]
    },
    "during": [
      "Elinden gelse beni bütün gün sikersin.",
      "Evet, sikim yalan söylemeyi pek beceremiyor."
    ],
    "after": {
      "open": "Sana sarılıp sikinin üstünde zıplarken öyle azdım ki… O heyecanı yine istiyorum.",
      "choices": [
        {
          "reply": "İçinde olmak aklımı öyle bir aldı ki bütün gün işime odaklanamadım. Bana bir tur daha borçlusun. Hatta iki.",
          "close": "İşte bu! Ben bir tura daha hazırım!"
        },
        {
          "reply": "Yine içine girebilecek miyim, yoksa hayal gücümle mi idare edeyim?",
          "close": "Böyle devam et de görelim, lafta mı kalacak."
        },
        {
          "reply": "Bir kere güzelce siktim diye şimdiden beni mi düşünüyorsun? Yandın sen.",
          "close": "Ha, şimdi inada bindirdim işte. Umarım kaybetmeyi seviyorsundur."
        }
      ]
    },
    "memories": [
      "Üstte olmak beni çok heyecanlandırdı. Yatakta onun üstüne oturdum ve içime girerken ona sarıldım.",
      "Yatakta üstümdeydi. İçine girerken beni öptü. Ne kadar gerildiğimi fark edince neredeyse gülecektim."
    ],
    "notice": "Bu örnekler site için çevrildi. Oyunda İngilizce sürümünü göreceksin."
  }
};
