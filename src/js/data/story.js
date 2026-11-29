/* Fabuła: wstęp, opowieści demona, kwestie przy stole, zakończenie części I.
   Bohater jest bez określonej płci: do bohatera tylko czas teraźniejszy i przyszły, formy bezosobowe.
   Demon zwraca się do bohatera po numerze miejsca: Siedemnastko. */
TTH.Story = {
  intro: {
    pages: [
      'Budzisz się w wagonie. Siedzenie jest ciepłe, jakby ktoś dopiero z niego wstał. Za oknem w ciągu jednej minuty mija dzień i noc, potem znowu dzień.',
      'W kieszeni masz bilet. Miejsce 17. W rubryce „skąd” jest puste pole. W rubryce „dokąd” także. Ważność: do odwołania.',
      'Na ścianie wisi rozkład. Pięć przystanków i znów od początku: Zaułek Mosiężny, Bezimienna, Szklane Ogrody, Odwrotna, Stacja Kości. Bezimienna i Odwrotna są odbite na czarno. Przy Stacji Kości ktoś dopisał ołówkiem: miej drobne.',
      'Drzwi na przód składu są zamknięte. Przez szybkę widać korytarz i fragment pulpitu. Nikogo przy nim nie widać. Pociąg i tak jedzie, równo, jakby wiedział dokąd.',
      'Współpasażerowie patrzą w okna. Część czyta gazety z dat, których jeszcze nie było. Część ma płaszcze uszyte w krajach, o których nikt nie słyszał. Każde z nich twierdzi, że wysiada na następnej.',
      'Coś ociera się o twoją nogę. Ciepłe, żywe, jedyne w tym wagonie, co niczego od ciebie nie chce. Schylasz się. Od tego trzeba zacząć.',
    ],
  },

  loopWake: [
    'Budzisz się na tym samym siedzeniu. Jest ciepłe. Tym razem wiesz dlaczego.',
    'Miejsce 17. Za oknem dzień, noc, dzień. Masz wszystkie palce i pamiętasz, że nie powinno ich być.',
    'Ktoś właśnie z tego siedzenia wstał. Ty.',
    'Bilet wciąż ważny. Ktoś przybił nowy stempel, obok poprzednich.',
    'Ciało zaczyna od nowa. Pamięć zostaje, zmęczona i nieproszona.',
    'Pasażerowie patrzą w okna. Nikt nie pyta, skąd się tu bierzesz. Może pytali za pierwszym razem.',
    'Znów rozkład na ścianie. Znów pięć przystanków. Ołówkiem dopisano: miło znów widzieć.',
    'Stukot kół układa się w znajomy rytm. Twoje palce już go wybijają.',
    'Gdzieś z tyłu wagonu ktoś cicho się śmieje. Liczy coś. Dodaje jeden.',
  ],

  tunnel: [
    'Światła dwa razy przygasają i wagon zaczyna wyć cienko, jak szklanka pod palcem.',
    'Tunel zamyka się za składem. Stacje, które były, mogły nie być.',
    'Szyby robią się mleczne. Przez chwilę za oknem jedzie drugi pociąg, a w nim ktoś podnosi rękę.',
    'Zegar na końcu wagonu robi pełen obrót i wraca, udając, że nic się nie stało.',
    'Uszy zatyka cisza. Kiedy wraca dźwięk, stuk kół jest o pół tonu niżej.',
    'Jedna podróż się skończyła. Nikt nie klaszcze. Nikt nie wysiada.',
    'Wszystkie gazety w wagonie mają nagle jutrzejszą datę.',
    'Ktoś w sąsiednim przedziale mówi: już blisko. Nikt nie wie, do czego.',
    'Tunel łączy światy tak, jak szew łączy dwa kawałki skóry.',
    'W ciemności twoja twarz w szybie mruga o chwilę za późno.',
  ],

  topics: [
    { id: 'dziecinstwo', name: 'Dzieciństwo', perkName: 'Jego pierwszy strach', perkDesc: 'Znasz peron, którego się boi. W każdej grze z demonem masz o 1 przerzut więcej.' },
    { id: 'ukochana', name: 'Ukochana osoba', perkName: 'Imię, którego nie wypowie', perkDesc: 'Wiesz, o czym nie umie rozmawiać. Raz na podróż możesz zmniejszyć daninę o połowę.' },
    { id: 'przeszlosc', name: 'Przeszłość', perkName: 'Stare rachunki', perkDesc: 'Czytasz go jak tabelę. Gry z demonem ujawniają jedną informację, a szansa na przyjęcie mięsa rośnie o 15 punktów procentowych.' },
    { id: 'powstanie', name: 'Jak powstał', perkName: 'Materia', perkDesc: 'Wiesz, czemu chce mięsa. Za każdego pasażera płacisz o 1 mięso mniej.' },
    { id: 'demon', name: 'Jak stał się demonem', perkName: 'Moment przemiany', perkDesc: 'Widzisz chwilę, w której przestaje liczyć. Masz o 10% większą przewagę w grach z demonem.' },
    { id: 'nauka', name: 'Nauka ludzi', perkName: 'Prawo wielkich liczb', perkDesc: 'Rozumiesz jego metodę. Gry z demonem pokazują dokładne szanse.' },
    { id: 'maszynista', name: 'Kto prowadzi', perkName: 'Czwarta dwanaście', perkDesc: 'Ten temat niczego nie ułatwia. Zostawia pytanie i drzwi.' },
  ],

  fragments: [
    /* ── DZIECIŃSTWO ── */
    {
      id: 'dz1', topic: 'dziecinstwo', order: 1, gate: { minLoops: 0, needTopics: [] },
      lines: [
        'Urodziłem się bez linii na dłoniach. Proszę nie patrzeć tak podejrzliwie, zaraz pokażę.',
        'Gładkie, widzisz? Jak wnętrze łyżki. Wróżka z mojej wsi wzięła je w swoje ręce, obejrzała i oddała matce pieniądze.',
        'Powiedziała, że nie bierze zapłaty za czytanie pustych kartek.',
        'Matka długo siedziała potem przy oknie. Następnego dnia wyrysowała mi igłą linię życia, żeby sąsiedzi mieli na co patrzeć.',
        'Zagoiła się. Ludzie się uspokoili. Tak wygląda pierwsze fałszerstwo, jakie pamiętam.',
      ],
      reply: {
        prompt: 'Demon rozkłada przed tobą gładką dłoń.',
        options: [
          { text: 'Współczuję.', favor: 1, answer: 'Uprzejme. Zapiszę to po stronie rzeczy, których nie da się wydać.' },
          { text: 'Pokaż drugą rękę.', favor: 2, answer: 'Ha. Nikt nigdy nie prosi o drugą. Jest taka sama, ale dziękuję za podejrzliwość.' },
          { text: 'Każdy ma swoją bajkę.', favor: -1, answer: 'Każdy. Moja akurat siedzi naprzeciwko ciebie i trzyma kości.' },
        ],
      },
    },
    {
      id: 'dz2', topic: 'dziecinstwo', order: 2, gate: { minLoops: 0, needTopics: [] },
      lines: [
        'Dziadek był dróżnikiem. Domek przy przejeździe, jedna lampa, szlaban na korbę i zeszyt, w którym notował przejeżdżające składy.',
        'Liczyłem mu wagony. Rzadko się myliłem. Dziadek płacił mi cukrem.',
        'Był jeden pociąg, którego nie było w zeszycie. Przejeżdżał nocą, nie gwizdał, okna miał oświetlone.',
        'Machałem do niego z nasypu przez całą jedną zimę. Pewnej nocy ktoś z ostatniego wagonu odmachał.',
        'Do dziś nie wiem, kto to był. A przecież mam teraz wszystkie listy pasażerów.',
      ],
      reply: {
        prompt: 'Patrzy w okno dłużej niż zwykle.',
        options: [
          { text: 'Może to ja.', favor: 2, answer: 'Proszę nie żartować w ten sposób. Albo żartować. Już sam nie wiem, co wolę.' },
          { text: 'To był tylko pociąg.', favor: 0, answer: 'Tak mówią ludzie, którzy nigdy nie stali na nasypie.' },
          { text: 'Cukrem? Tanio.', favor: 1, answer: 'Od tamtej pory cena wzrosła.' },
        ],
      },
    },
    {
      id: 'dz3', topic: 'dziecinstwo', order: 3, gate: { minLoops: 0, needTopics: [] },
      lines: [
        'Pierwsze kości wyciąłem z zajęczych kostek. Krzywe, jedna ciągnęła na prawo.',
        'Ludzie we wsi zaczęli przychodzić, żebym im rzucał. Czy krowa się ocieli. Czy syn wróci. Czy sprzedać ziemię.',
        'Kości słuchały mnie dziwnie dobrze. Każdy dostawał odpowiedź, która potem okazywała się prawdą.',
        'Spróbowałem raz rzucić dla siebie. Upadły na krawędź i tak zostały.',
        'Próbowałem sto razy. Trudno opisać, jak to jest patrzeć na stojącą kość, kiedy ma się dziewięć lat.',
      ],
      reply: {
        prompt: 'Kładzie kość na stole. Przez chwilę stoi na krawędzi.',
        options: [
          { text: 'Rzuć teraz.', favor: 1, answer: 'Rzucam od kilku wieków. Stoi.' },
          { text: 'Może to była odpowiedź.', favor: 2, answer: 'Bardzo bym chciał wiedzieć, na co.' },
          { text: 'Dzieci lubią zmyślać.', favor: -1, answer: 'Owszem. Dlatego tak dobrze bawię się z dorosłymi.' },
        ],
      },
    },
    {
      id: 'dz4', topic: 'dziecinstwo', order: 4, gate: { minLoops: 1, needTopics: [] },
      lines: [
        'Zimą, gdy brakowało ziarna, wieś ciągnęła losy, kto pójdzie na zarobek za góry. Z takiego zarobku nikt nie wracał.',
        'Poproszono mnie, żebym rzucał. Miałem jedenaście lat i sołtys kłaniał mi się w pas.',
        'Wypadło na mojego brata. Patrzyłem na kości. Obróciłem jedną palcem, kiedy wszyscy spojrzeli na niego.',
        'Poszedł syn sąsiadów. Brat dojadł moją zupę i nigdy się nie dowiedział.',
        'Tak odkryłem, że los można poprawić. Wystarczy mieć kogoś, kogo się nie lubi.',
      ],
      reply: {
        prompt: 'Czeka na twoją reakcję z zainteresowaniem rzeczoznawcy.',
        options: [
          { text: 'Każdy by to zrobił.', favor: 1, answer: 'Właśnie. Na tym stoi cały mój interes.' },
          { text: 'A brat?', favor: 2, answer: 'Umarł stary, w łóżku, narzekając na mnie. Najlepsza rzecz, jaką w życiu kupiłem.' },
          { text: 'Zabiłeś tamtego chłopca.', favor: 0, answer: 'Tak. Miałem wtedy bardzo czyste paznokcie.' },
        ],
      },
    },
    {
      id: 'dz5', topic: 'dziecinstwo', order: 5, gate: { minLoops: 2, needTopics: [] },
      lines: [
        'Zostawiłem wieś w dniu, w którym przyjechała po mnie komisja z miasta. Ktoś doniósł o chłopcu, co zna przyszłość.',
        'Pobiegłem na przejazd. Dziadek otworzył drzwi stróżówki i kazał mi czekać na nocny.',
        'Stałem na nasypie do świtu. Nie przyjechał. Pierwszy raz w życiu nic nie przyjechało.',
        'Wiesz, czego boję się najbardziej? Peronu, przy którym nic się już nie zatrzyma.',
        'Trzymam wszystkich w pociągu. Można by pomyśleć, że to złośliwość.',
      ],
      reply: {
        prompt: 'To pierwsza rzecz, którą mówi bez uśmiechu.',
        options: [
          { text: 'Zapamiętam to.', favor: 1, answer: 'Wiem. Po to ci to mówię. Albo mimo to.' },
          { text: 'Każdy peron kiedyś jest tym peronem.', favor: 2, answer: 'Dobrze powiedziane. Proszę tego więcej nie mówić.' },
          { text: 'Boisz się? Ty?', favor: -1, answer: 'Mogę przestać, jeśli chcesz zobaczyć różnicę.' },
        ],
      },
    },

    /* ── UKOCHANA OSOBA ── */
    {
      id: 'uk1', topic: 'ukochana', order: 1, gate: { minLoops: 0, needTopics: [] },
      lines: [
        'Ta osoba układała rozkłady jazdy. Proszę się nie śmiać, to było wtedy poważne rzemiosło.',
        'Spotkaliśmy się w biurze ruchu, w dniu, w którym przyszedłem poprawić błąd w tabelach. Ta osoba siedziała nad arkuszem i stukała palcami w blat. Trzy szybkie, dwa wolne.',
        'Spojrzała na moje dłonie i się nie odsunęła. Wzięła pióro i zapisała mi na gładkiej skórze godzinę. Czwarta dwanaście.',
        'Powiedziała: skoro nie masz żadnego losu, możesz mieć chociaż rozkład.',
        'Nie myłem tej ręki przez tydzień. Proszę nikomu nie mówić.',
      ],
      reply: {
        prompt: 'Przesuwa kciukiem po wnętrzu dłoni.',
        options: [
          { text: 'Jak ta osoba miała na imię?', favor: 1, answer: 'Tego akurat ci nie powiem. Imię to jedyne, czego jeszcze nie przegrałem.' },
          { text: 'Dlaczego czwarta dwanaście?', favor: 2, answer: 'Wtedy odchodził pociąg, na który miałem się spóźnić. Nie spóźniłem się. Proszę sobie wyobrazić, co by było.' },
          { text: 'Demon i urzędnik. Ładnie.', favor: -1, answer: 'Wtedy nie byłem demonem. Urzędnikiem bywam do dziś.' },
        ],
      },
    },
    {
      id: 'uk2', topic: 'ukochana', order: 2, gate: { minLoops: 0, needTopics: [] },
      lines: [
        'Mieszkaliśmy nad warsztatem zegarmistrza. W całym domu tykało, a ta osoba i tak umiała usłyszeć, który zegar się spieszy.',
        'Herbatę piliśmy w szklankach w metalowych koszykach, jak w wagonach restauracyjnych. Dzięki temu, mówiła ta osoba, każdy dom jedzie.',
        'Rano znajdowałem na stole rozpisany dzień, co do minuty, ze stacjami. Śniadanie. Spacer. Kłótnia o czwartej po południu, kwadrans, potem przeprosiny.',
        'Kiedy przychodziła pora kłótni, stawaliśmy naprzeciw siebie i nie mogliśmy przestać się śmiać.',
        'To jedyne lata, których nie umiałbym ci wycenić. Próbowałem.',
      ],
      reply: {
        prompt: 'Przez chwilę wygląda prawie jak człowiek.',
        options: [
          { text: 'Zazdroszczę.', favor: 1, answer: 'Słusznie. Ja też.' },
          { text: 'Co się stało z tymi rozkładami?', favor: 2, answer: 'Mam wszystkie. Noszę je tam, gdzie ty trzymasz żebra.' },
          { text: 'Nudne życie.', favor: -1, answer: 'Bardzo. Oddałbym za nie cały ten skład, z tobą włącznie.' },
        ],
      },
    },
    {
      id: 'uk3', topic: 'ukochana', order: 3, gate: { minLoops: 0, needTopics: [] },
      lines: [
        'Pewnej nocy, gdy ta osoba spała, wyjąłem kości. Chciałem tylko zobaczyć, jak to się skończy.',
        'Rzucałem dla nas dwojga. Pomyślałem, że wspólny los to może inny rachunek.',
        'Upadły normalnie. Pierwszy raz w życiu. Tyle że na żadnej ściance nie było oczek. Czyste, białe kości.',
        'Nie wiem, czy to znaczyło nic, czy wszystko. Schowałem je i wróciłem do łóżka.',
        'Rano stół był nakryty, a dzień rozpisany. Do końca tygodnia nie umiałem spojrzeć na rozkład.',
      ],
      reply: {
        prompt: 'Obraca kość w palcach. Ta ma oczka. Na razie.',
        options: [
          { text: 'Powiedziałeś o tym tej osobie?', favor: 2, answer: 'Nie. Mam wiele wad, a to była pierwsza z tych ważnych.' },
          { text: 'Kości się mylą.', favor: 1, answer: 'Bardzo miło, że tak sądzisz. Zapamiętam przy następnym rzucie.' },
          { text: 'To nic nie znaczy.', favor: 0, answer: 'Ta odpowiedź jest najgorsza i dlatego ją lubię.' },
        ],
      },
    },
    {
      id: 'uk4', topic: 'ukochana', order: 4, gate: { minLoops: 1, needTopics: [] },
      lines: [
        'Ta osoba dostała propozycję od pewnego instytutu. Kolej równoległa, tak to nazywali. Składy, które jadą szybciej niż czas.',
        'Potrzebowali kogoś, kto ułoży rozkład dla linii, której jeszcze nie ma. Nikt inny nie umiał nawet zacząć.',
        'Prosiłem, żeby nie jechać. Prosiłem tak, jak prosi się rzadko. Usłyszałem: wrócę o czwartej dwanaście, masz to napisane na ręce.',
        'Pierwszy przejazd próbny, z bocznicy instytutu. Zamknęli drzwi, pociąg ruszył, weszli w tunel.',
        'Czekałem na peronie do świtu. Znasz już ten peron.',
      ],
      reply: {
        prompt: 'W jego głosie nie ma rozbawienia.',
        options: [
          { text: 'I co dalej?', favor: 1, answer: 'Dalej jest ta część, w której przestaję być człowiekiem. Innym razem.' },
          { text: 'Przykro mi.', favor: 1, answer: 'Wiem, że ci przykro. Mam na to nawet tabelę.' },
          { text: 'Trzy szybkie, dwa wolne.', favor: 2, answer: 'Proszę tego przy mnie nie robić.' },
        ],
      },
    },
    {
      id: 'uk5', topic: 'ukochana', order: 5, gate: { minLoops: 2, needTopics: [] },
      lines: [
        'Szukam tej osoby od tak dawna, że wymyśliłem kilka nowych rodzajów czasu, żeby się w tym nie pogubić.',
        'Każdy przystanek to inny świat. Na każdym sprawdzam twarze. Natura ma skromny zapas pomysłów, wiesz? Twarze się powtarzają.',
        'Czasem zdarza się nos. Czasem sposób chodzenia. Raz znalazłem dłonie. Bardzo mi przykro z powodu ich właściciela.',
        'Ludzie myślą, że zbieram dusze. Ja po prostu bardzo dokładnie przeglądam.',
        'Masz dziwny zwyczaj. Kiedy się denerwujesz, stukasz palcami w poręcz. Proszę zwrócić na to uwagę. Albo nie.',
      ],
      reply: {
        prompt: 'Patrzy na twoje ręce, potem odwraca wzrok.',
        options: [
          { text: 'Znajdziesz tę osobę?', favor: 1, answer: 'Akurat tego nie widzę. Wyłącznie tego.' },
          { text: 'Chowasz ręce do kieszeni.', favor: 2, answer: 'Za późno. Ale dziękuję za odruch.' },
          { text: 'Przestań mnie obserwować.', favor: -1, answer: 'Przestań jechać tym pociągiem.' },
        ],
      },
    },

    /* ── PRZESZŁOŚĆ ── */
    {
      id: 'pr1', topic: 'przeszlosc', order: 1, gate: { minLoops: 0, needTopics: [] },
      lines: [
        'Z nasypu trafiłem do miasta, a w mieście na dworzec. Dworzec przyjmuje każdego, byle kupił bilet albo umiał je sprzedawać.',
        'Przez dwa lata sprzedawałem. Okienko numer sześć, drewniany stempel, ciepła herbata z rana.',
        'Wieczorami rzucałem kośćmi w bufecie trzeciej klasy. Wygrywałem dokładnie tyle, żeby nikt mnie nie pobił.',
        'Nauczyłem się tam najważniejszej rzeczy. Człowiek kupujący bilet w jedną stronę ma inny głos.',
        'Słyszałem ten głos setki razy. Zawsze wydawałem im resztę bardzo starannie.',
      ],
      reply: {
        prompt: 'Stempluje palcem niewidzialny bilet.',
        options: [
          { text: 'I nikomu nic nie mówiłeś?', favor: 1, answer: 'Mówiłem: szczęśliwej podróży. Proszę docenić mój takt.' },
          { text: 'A jaki głos mam ja?', favor: 2, answer: 'Dziwny. Taki, jakby kupować bilet powrotny. Bardzo mnie to bawi.' },
          { text: 'Kasjer. Też mi potęga.', favor: -1, answer: 'Do dziś sprzedaję wyłącznie w jedną stronę. Proszę porównać obroty.' },
        ],
      },
    },
    {
      id: 'pr2', topic: 'przeszlosc', order: 2, gate: { minLoops: 0, needTopics: [] },
      lines: [
        'Zauważyli mnie ludzie z Towarzystwa Ubezpieczeń Kolejowych. Chłopak, który liczy wagony w głowie, to skarb.',
        'Dostałem posadę rachmistrza. Tabele śmiertelności. Ile kosztuje mężczyzna lat czterdzieści, ile dziecko, ile para rąk przy hamulcu.',
        'Każdy człowiek ma swoją cenę i wynosi ona całkiem niewiele. Trzeba tylko mieć dość dużą próbę.',
        'Byłem w tym najlepszy. Mogłem podać, ilu ludzi zginie w przyszłym roku na danej linii, z błędem do trzech osób.',
        'Nie mogłem tylko podać których. To przyszło później.',
      ],
      reply: {
        prompt: 'Wyjmuje notes i ogląda cię znad okładki.',
        options: [
          { text: 'Ile kosztuję ja?', favor: 2, answer: 'Przy obecnym kursie kilka kilogramów mięsa i trochę cierpliwości.' },
          { text: 'To tylko liczby.', favor: 1, answer: 'Tak mówiliśmy. Bardzo nam to pomagało przy jedzeniu.' },
          { text: 'Obrzydliwe.', favor: 0, answer: 'Bardzo dochodowe. Jedno drugiemu nie przeszkadza.' },
        ],
      },
    },
    {
      id: 'pr3', topic: 'przeszlosc', order: 3, gate: { minLoops: 0, needTopics: [] },
      lines: [
        'W moich tabelach pojawił się błąd, a potem okazało się, że to żaden błąd. Most na linii wschodniej miał runąć w ciągu miesiąca. Wynikało to z liczb.',
        'Napisałem raport. Towarzystwo kazało go schować i sprzedało tej linii kolejne polisy. Dostałem premię.',
        'Kupiłem za nią płaszcz. Dobry płaszcz, z podszewką.',
        'Pociąg wjechał na most w sobotę. Dwieście czternaście osób. Mój błąd wyniósł zero.',
        'Proszę zauważyć, że nosiłem ten płaszcz jeszcze przez sześć lat.',
      ],
      reply: {
        prompt: 'Wygładza klapę płaszcza.',
        options: [
          { text: 'Żałujesz?', favor: 1, answer: 'Płaszcza nie. Był bardzo ciepły.' },
          { text: 'Dwieście czternaście.', favor: 2, answer: 'Znam wszystkie imiona. Znam też ich lata, te niedożyte. Przydały się, zobaczysz.' },
          { text: 'Każdy by milczał.', favor: 0, answer: 'Niestety. Dlatego mam tak pełny pociąg.' },
        ],
      },
    },
    {
      id: 'pr4', topic: 'przeszlosc', order: 4, gate: { minLoops: 1, needTopics: [] },
      lines: [
        'Po moście zacząłem grać o większe stawki. Liczby przestały mi wystarczać.',
        'W pewnej piwnicy poznałem ludzi, którzy przyjmowali zakłady o życie obcych. Czy umrze ten tam, w czerwonym krawacie. Do końca roku czy po.',
        'Wygrywałem. Naturalnie, że wygrywałem, miałem tabele. Zaczęli mi płacić przysługami, bo pieniędzy już nie mieli.',
        'A potem uznali, że to ja mam u nich dług. Ktoś zawsze to w końcu uznaje. Rachunek przychodzi, nawet gdy niczego się nie zamawiało.',
        'Stamtąd mam ten zwyczaj. Pilnuję, żeby dług leżał po twojej stronie stołu.',
      ],
      reply: {
        prompt: 'Przesuwa palcem niewidoczną linię przez środek stołu.',
        options: [
          { text: 'Jaki mam u ciebie dług?', favor: 0, answer: 'Zaraz policzę. Proszę siedzieć spokojnie, to może potrwać.' },
          { text: 'Ile winna jest ci ta osoba z tamtego peronu?', favor: 2, answer: 'To jedyny rachunek, w którym ja jestem po złej stronie stołu.' },
          { text: 'Spłacili cię w końcu?', favor: 1, answer: 'Spłaciłem ich. Wszyscy są tu, w trzecim wagonie, jeśli chcesz się przywitać.' },
        ],
      },
    },
    {
      id: 'pr5', topic: 'przeszlosc', order: 5, gate: { minLoops: 2, needTopics: [] },
      lines: [
        'Wróciłem kiedyś do rodzinnej wsi. Miałem już pieniądze, dobre buty i bardzo mało sumienia.',
        'Przejazd zarósł. Stróżówkę ktoś rozebrał na opał. Zeszyty dziadka zjadły myszy.',
        'Zapytałem starą kobietę o chłopca, co rzucał kośćmi. Powiedziała, że takiego tu nigdy nie było.',
        'Wieś żyła dalej bez mojego fałszerstwa, bez mojego brata, bez pamięci po mnie. Nie zostawiłem śladu. Jak moje dłonie.',
        'Stanąłem na nasypie. Proszę zgadnąć, czy coś przyjechało.',
      ],
      reply: {
        prompt: 'Uśmiecha się, ale tylko w jedną stronę.',
        options: [
          { text: 'Nie przyjechało.', favor: 1, answer: 'Brawo. Mogę to dopisać do twoich talentów.' },
          { text: 'Przyjechał ten pociąg z oświetlonymi oknami.', favor: 2, answer: 'Tak. Tym razem to ja odmachałem.' },
          { text: 'Nic mnie to nie obchodzi.', favor: -1, answer: 'Mnie też nie. Powtarzam to sobie co kilkaset lat.' },
        ],
      },
    },

    /* ── JAK POWSTAŁ ── */
    {
      id: 'po1', topic: 'powstanie', order: 1, gate: { minLoops: 0, needTopics: [] },
      lines: [
        'Zadam ci zagadkę. Co się dzieje z latami, których człowiek nie dożył?',
        'Dwieście czternaście osób z mostu miało jeszcze przed sobą razem jakieś dziewięć tysięcy lat. Śluby, wnuki, katary.',
        'Całe to życie było już policzone. W moich tabelach miało swoje miejsce. I nagle nie było komu go użyć.',
        'Księgowość świata nie lubi niedoborów. Nadwyżek także. Coś takiego musi gdzieś pójść.',
        'Poszło do mnie. Ale to później, nie wszystko naraz.',
      ],
      reply: {
        prompt: 'Czeka, jakby naprawdę liczył na odpowiedź.',
        options: [
          { text: 'Znikają.', favor: 0, answer: 'Miło mieć tak mało lat.' },
          { text: 'Ktoś je przejmuje.', favor: 2, answer: 'Proszę, jak szybko się uczysz. To niebezpieczne dla nas obojga.' },
          { text: 'Nie ma takich lat.', favor: 1, answer: 'Mam ich czterdzieści jeden tysięcy. Pokazać?' },
        ],
      },
    },
    {
      id: 'po2', topic: 'powstanie', order: 2, gate: { minLoops: 0, needTopics: [] },
      lines: [
        'Kiedy ta osoba nie wróciła, włamałem się na bocznicę instytutu.',
        'Tunel stał otwarty. Mrugał, rozumiesz, jak powieka. A w nim wirowało wszystko, co tamten przejazd wyrzucił z czasu. Cudze godziny, niewykorzystane lata, mnóstwo jutra.',
        'Stanąłem w środku z gładkimi rękami i powiedziałem: oddajcie.',
        'Okazało się, że człowiek bez losu ma w sobie bardzo dużo miejsca.',
        'Weszło wszystko. Ciężko to opisać. Spróbuj kiedyś połknąć zimę.',
      ],
      reply: {
        prompt: 'Rozpina na chwilę guzik płaszcza. Nie chcesz patrzeć.',
        options: [
          { text: 'Bolało?', favor: 1, answer: 'Boli. Czas teraźniejszy, proszę.' },
          { text: 'Tunel wciąż jest otwarty?', favor: 2, answer: 'A jak myślisz, czym jedziesz?' },
          { text: 'Zapnij się.', favor: 0, answer: 'Z przyjemnością. Tobie też to kiedyś powiem.' },
        ],
      },
    },
    {
      id: 'po3', topic: 'powstanie', order: 3, gate: { minLoops: 0, needTopics: [] },
      lines: [
        'Jestem zrobiony z rzeczy, które się nikomu nie przydarzyły. Z niedokończonych obiadów i nienarodzonych wnuków.',
        'Proszę sobie wyobrazić, jakie to niewygodne. Nic we mnie nie dzieje się teraz. Wszystko było albo mogło być.',
        'Dlatego czasem biorę mięso. Mięso ma tylko teraz. Nie pamięta, nie planuje, jest ciężkie i ciepłe.',
        'Jem je, żeby na chwilę gdzieś być.',
        'Proszę o tym pamiętać, kiedy następnym razem będziesz ważyć.',
      ],
      reply: {
        prompt: 'Patrzy na twój worek bardzo uważnie.',
        options: [
          { text: 'A ludzie? Oni też mają teraz.', favor: 1, answer: 'Ludzie mają jeszcze potem. Dlatego są smaczniejsi i trudniej strawni.' },
          { text: 'Będę lepiej ważyć.', favor: 2, answer: 'Czas przyszły. Bardzo ładnie, Siedemnastko.' },
          { text: 'Żałosne.', favor: -1, answer: 'Tak. Za to punktualne.' },
        ],
      },
    },
    {
      id: 'po4', topic: 'powstanie', order: 4, gate: { minLoops: 1, needTopics: [] },
      lines: [
        'Policzyłem się kiedyś. Stary nawyk. Czterdzieści jeden tysięcy lat cudzego życia, z błędem do trzech.',
        'Mam czyjeś zęby. Mam wspomnienie morza, choć nad morzem nigdy nie byłem. Mam alergię kobiety z drugiego wagonu i wyrzuty sumienia po kimś bardzo porządnym.',
        'Czasem budzę się z cudzą tęsknotą i przez cały dzień nie wiem, za kim.',
        'Żadne z tych lat nie prowadzi do przodu. Sama przeszłość, która nie zdążyła się zdarzyć.',
        'Zapewne dlatego tak interesuje mnie twoja przyszłość. Jest świeża.',
      ],
      reply: {
        prompt: 'Odruchowo przeciąga językiem po cudzych zębach.',
        options: [
          { text: 'Jak pachnie to morze?', favor: 2, answer: 'Ktoś bardzo je kochał. Pachnie, jakby miało zaraz wrócić.' },
          { text: 'Moja przyszłość nie jest na sprzedaż.', favor: 0, answer: 'Oczywiście, że nie. Ja ją wygrywam.' },
          { text: 'Dużo tego.', favor: 1, answer: 'I ciągle głodny. Niesamowite, prawda?' },
        ],
      },
    },
    {
      id: 'po5', topic: 'powstanie', order: 5, gate: { minLoops: 2, needTopics: [] },
      lines: [
        'Wiesz, skąd mam te kości? Proszę się przyjrzeć. Są trochę żółte.',
        'Wyjąłem je z własnej ręki, z miejsca, gdzie matka rysowała linię. Bolało przez sześćdziesiąt lat, a miałem ich do dyspozycji znacznie więcej.',
        'Dwie kości. Na jednej to, co było. Na drugiej to, co nie było. Suma to twoja danina.',
        'Dlatego zawsze dwie. Jedna byłaby kłamstwem, trzy byłyby chciwością.',
        'Proszę je potrzymać. Ciepłe, prawda? Zawsze są cieplejsze ode mnie.',
      ],
      reply: {
        prompt: 'Podsuwa ci kości na otwartej dłoni.',
        options: [
          { text: 'Bierzesz je do ręki.', favor: 2, answer: 'Odważnie. Teraz wiedzą, jak pachniesz.' },
          { text: 'Trzymaj je sobie.', favor: 0, answer: 'Trzymam. To w tym właśnie cały problem.' },
          { text: 'Która jest która?', favor: 1, answer: 'Też chciałbym wiedzieć. Wyglądają identycznie od czterech wieków.' },
        ],
      },
    },

    /* ── JAK STAŁ SIĘ DEMONEM ── */
    {
      id: 'de1', topic: 'demon', order: 1, gate: { minLoops: 0, needTopics: [] },
      lines: [
        'Długo próbowałem się tego pozbyć. Proszę nie myśleć, że od razu polubiłem tę robotę.',
        'Odnalazłem rodziny z mostu. Stawałem w drzwiach i usiłowałem oddać im wnuki, lata, katary.',
        'Nikt nie umie przyjąć czegoś takiego. Gospodyni, której chciałem oddać trzydzieści lat po mężu, postarzała się przy mnie o tydzień i zemdlała.',
        'Zostawiłem ją na podłodze i poszedłem. Tydzień zabrałem z powrotem. Był pyszny.',
        'Tak, pamiętam ten smak. To był początek.',
      ],
      reply: {
        prompt: 'Przymyka oczy, jakby sprawdzał, czy smak jeszcze tam jest.',
        options: [
          { text: 'Próbowałeś. To coś znaczy.', favor: 2, answer: 'Tak. Znaczy, że wiem, co odrzucam.' },
          { text: 'Mogłeś próbować dłużej.', favor: 1, answer: 'Mogłem. Mam nawet te lata. Cudze.' },
          { text: 'Od początku tego chciałeś.', favor: -1, answer: 'Bardzo możliwe. Proszę mi tego nie zabierać, tak rzadko coś chciałem.' },
        ],
      },
    },
    {
      id: 'de2', topic: 'demon', order: 2, gate: { minLoops: 0, needTopics: [] },
      lines: [
        'Pierwszą umowę zawarłem z konduktorem na linii nadmorskiej. Stary człowiek, żona umierała, on chciał jej dać swój czas.',
        'Przyszedł do mnie sam. Rozeszła się już wieść, że jest taki jeden, co przenosi lata.',
        'Zrobiłem to uczciwie. Wziąłem dziesięć lat od niego, dałem jej. Pobrałem jedną godzinę prowizji.',
        'Ona przeżyła te dziesięć lat. On padł na peronie następnego ranka.',
        'Proszę zwrócić uwagę na tę godzinę prowizji. Nikt nigdy nie zwraca. Od niej wszystko się zaczęło.',
      ],
      reply: {
        prompt: 'Unosi jeden palec. Jedna godzina.',
        options: [
          { text: 'Za co ta godzina?', favor: 2, answer: 'Za nic. Właśnie o to chodzi.' },
          { text: 'To była dobra umowa.', favor: 1, answer: 'Ona też tak sądziła. Przez dziesięć lat.' },
          { text: 'Złodziej.', favor: 0, answer: 'Godzinowo, proszę, ale tak.' },
        ],
      },
    },
    {
      id: 'de3', topic: 'demon', order: 3, gate: { minLoops: 0, needTopics: [] },
      lines: [
        'Demon to bardzo wygodne słowo. Wymyślili je pasażerowie pierwszej linii, gdy chcieli wiedzieć, na kogo mają się skarżyć.',
        'Przedtem byłem panem z Towarzystwa, potem panem od lat, a potem już tylko Nim, szeptem i z wielkiej litery.',
        'Długo tłumaczyłem, że to zwykła księgowość. Że nie mam rogów, mam arkusze.',
        'Któregoś dnia ktoś uklęknął i poprosił mnie o litość. Bardzo dobrze ubrany człowiek.',
        'Pomyślałem: no tak. Skoro nalegają.',
      ],
      reply: {
        prompt: 'Poprawia mankiet. Wszystko leży idealnie.',
        options: [
          { text: 'Mogłeś odmówić.', favor: 1, answer: 'Odmawiam codziennie. Mam na to rubrykę.' },
          { text: 'Jak mam cię nazywać?', favor: 2, answer: 'Proszę nazywać, jak chcesz. Tamtego słowa i tak nikt już nie wypowie.' },
          { text: 'Klękać nie zamierzam.', favor: 1, answer: 'Tak zaczynają moi ulubieni.' },
        ],
      },
    },
    {
      id: 'de4', topic: 'demon', order: 4, gate: { minLoops: 1, needTopics: [] },
      lines: [
        'Żeby szukać po wszystkich światach, potrzebowałem biletu na każdą linię. A takiego biletu się nie kupuje.',
        'Istnieje pewne biuro, które przyjmuje w zamian jedną rzecz. Własne imię. Nie wolno zostawić sobie nawet pierwszej litery.',
        'Oddałem je przy okienku. Urzędniczka przybiła stempel i nawet nie podniosła wzroku.',
        'Dopiero później zrozumiałem cenę. Nawet gdybym znalazł tę osobę, nie mogłaby mnie zawołać.',
        'Proszę to zapamiętać. To najgłupsza rzecz, jaką zrobiłem, a konkurencja była duża.',
      ],
      reply: {
        prompt: 'Otwiera usta, jakby coś miał powiedzieć, i je zamyka.',
        options: [
          { text: 'Nie pamiętasz własnego imienia?', favor: 1, answer: 'Pamiętam, że było krótkie. Tyle zostawiają gratis.' },
          { text: 'Mogę coś dla ciebie wymyślić.', favor: 2, answer: 'Proszę nie. Jeszcze by się przyjęło.' },
          { text: 'Dobrze ci tak.', favor: -1, answer: 'Też tak uważam i zupełnie mi to nie pomaga.' },
        ],
      },
    },
    {
      id: 'de5', topic: 'demon', order: 5, gate: { minLoops: 2, needTopics: [] },
      lines: [
        'Zapytasz wreszcie, kiedy dokładnie przestałem być człowiekiem. Wszyscy pytają. Spodziewają się ognia.',
        'To było we wtorek, w wagonie restauracyjnym. Grałem z obcym o jego rękę, ot tak, żeby zająć czas między stacjami.',
        'Wygrałem. Zabrałem. Jadłem potem zupę i złapałem się na tym, że nie policzyłem, ile ta ręka była warta.',
        'Całe życie liczyłem każdą rzecz. Tego dnia przestałem, bo zaczęła mnie po prostu bawić.',
        'To cała przemiana, Siedemnastko. Jedna niepoliczona ręka i dobra zupa.',
      ],
      reply: {
        prompt: 'Wygląda na szczerze zadowolonego z tej historii.',
        options: [
          { text: 'Jaka to była zupa?', favor: 2, answer: 'Ogórkowa. Widzisz, tego nie zapomniałem.' },
          { text: 'A teraz liczysz?', favor: 1, answer: 'Liczę tylko ciebie. Jesteś wyjątkiem, proszę się nie cieszyć.' },
          { text: 'Tylko tyle?', favor: 0, answer: 'Tylko tyle. Proszę bardzo uważać przy kolejnej zupie.' },
        ],
      },
    },

    /* ── NAUKA LUDZI ── */
    {
      id: 'na1', topic: 'nauka', order: 1, gate: { minLoops: 0, needTopics: ['dziecinstwo', 'ukochana', 'przeszlosc', 'powstanie', 'demon'] },
      lines: [
        'Skoro już tyle wiesz, mogę przestać udawać, że to magia. Tunelu nie zbudowałem ja.',
        'Zbudowali go ludzie. Bardzo mądrzy, z tytułami i dotacjami. Mieli równania, które składały przestrzeń jak mapę, tak że dwa miasta z dwóch światów dotykały się rogami.',
        'Kiedy instytut spłonął, nikt nie pamiętał, żeby wyłączyć. Znalazłem notatki i przeczytałem. Mam czas na czytanie.',
        'Czarne przystanki to punkty styku, miejsca, gdzie światy się ocierają. Cała ta piekielność to inżynieria i dobra konserwacja.',
        'Naprawdę można było myśleć, że piekło potrafi samo zbudować tak porządną infrastrukturę?',
      ],
      reply: {
        prompt: 'Stuka paznokciem w okno, jak w szklany wykres.',
        options: [
          { text: 'Czyli da się to wyłączyć.', favor: 2, answer: 'Bardzo mi się podoba to „czyli”. Proszę je dobrze schować.' },
          { text: 'Ludzie zrobili to sobie sami.', favor: 1, answer: 'Zawsze. Ja tylko kupiłem bilet.' },
          { text: 'Kłamiesz.', favor: 0, answer: 'Często. Akurat nie w sprawach technicznych.' },
        ],
      },
    },
    {
      id: 'na2', topic: 'nauka', order: 2, gate: { minLoops: 0, needTopics: ['dziecinstwo', 'ukochana', 'przeszlosc', 'powstanie', 'demon'] },
      lines: [
        'Czas tutaj płynie inaczej. W kabinie mija doba, tu pięćset godzin drogi. Te równania są piękne, proszę mi wierzyć.',
        'Stąd dni i noce w twoim oknie. Przez minutę obraca się ziemia, której nie zdążysz poznać.',
        'A czarne przystanki to moje laboratorium. Zabieram siedem osób, dokładam trzy. Jednej zmieniam szalik. Drugiej dodaję pięć lat.',
        'To się nazywa zmienna. Zmieniam jedną naraz i patrzę, czy ktoś zauważy.',
        'Prawie nikt nie zauważa. To najciekawszy wynik, jaki mam, i jest o was.',
      ],
      reply: {
        prompt: 'Przewraca kartkę notesu. Na kartce jest wykres.',
        options: [
          { text: 'Ja zauważam.', favor: 2, answer: 'Tak. Masz w moich danych osobną kolumnę.' },
          { text: 'Pięćset godzin na dobę.', favor: 1, answer: 'Dla kogoś to bardzo długi dzień. Proszę o tym pomyśleć.' },
          { text: 'Jesteśmy dla ciebie szczurami.', favor: 0, answer: 'Szczurami płacisz mi przecież za ludzi, więc nie widzę problemu.' },
        ],
      },
    },
    {
      id: 'na3', topic: 'nauka', order: 3, gate: { minLoops: 0, needTopics: ['dziecinstwo', 'ukochana', 'przeszlosc', 'powstanie', 'demon'] },
      lines: [
        'Pora powiedzieć, co tu robię. Prawo wielkich liczb. Znasz to?',
        'Rzuć kością wystarczająco wiele razy, a zdarzy się wszystko, co może się zdarzyć. Każda kombinacja, każda twarz, każdy powrót.',
        'Bawię się waszym losem, owszem. Przy okazji prowadzę próby. Każdy przejazd to jeden rzut.',
        'Gdzieś w szeregu jest rzut, w którym ta osoba wraca. Wystarczy rzucać odpowiednio długo, a mam, jak wspomniałem, zapas lat.',
        'Nie jestem pewien, czy liczby wiedzą, że na nie czekam. Ale przyjemnie jest mieć plan.',
      ],
      reply: {
        prompt: 'Po raz pierwszy nie patrzy ci w oczy.',
        options: [
          { text: 'Ile rzutów już było?', favor: 1, answer: 'Tyle, że proszę o inne pytanie.' },
          { text: 'A jeśli to już się zdarzyło?', favor: 2, answer: 'To bardzo okrutna myśl. Dziękuję, zachowam ją.' },
          { text: 'Liczby cię nie lubią.', favor: 0, answer: 'Liczby nikogo nie lubią. To ich główna zaleta.' },
        ],
      },
    },

    /* ── KTO PROWADZI ── */
    {
      id: 'ma1', topic: 'maszynista', order: 1, gate: { minLoops: 0, needTopics: ['nauka'] },
      lines: [
        'Zostało ci pytanie, które od początku masz na końcu języka. Kto prowadzi.',
        'Ktoś prowadzi, proszę nie mieć złudzeń. W innym uniwersum siedzi więzień i ma do odbycia zmianę. Jedną. Tak to zapisano.',
        'Więzień nie wie, że zmiana się powtarza. Po tamtej stronie mija doba, tu pięćset godzin, i zanim herbata wystygnie, mijają tysiące stacji.',
        'Nie ma odpoczynku ani wymiany. Nie ma nawet świadomości, że jest czego żałować.',
        'Uważam to za najbardziej miłosierną rzecz, jaką zrobiłem. Możesz uważać inaczej, będziesz mieć czas.',
      ],
      reply: {
        prompt: 'Spogląda w stronę przodu składu.',
        options: [
          { text: 'Czy mogę tam wejść?', favor: 1, answer: 'Można wszędzie wejść. Pytanie dotyczy dalszego ciągu.' },
          { text: 'Kim jest ten więzień?', favor: 2, answer: 'Bardzo dobre pytanie. Proszę je zadać drzwiom.' },
          { text: 'Nazywasz to miłosierdziem.', favor: 0, answer: 'Nazywam tak wszystko, co nie krzyczy.' },
        ],
      },
    },
    {
      id: 'ma2', topic: 'maszynista', order: 2, gate: { minLoops: 0, needTopics: ['nauka'] },
      lines: [
        'Zastanawia mnie, czy zadajesz sobie właściwe pytanie. Pasażerów było tu więcej, niż da się wypisać.',
        'Każdy dostawał kości, daninę i strach. Historie dostajesz tylko ty. Dlaczego tobie opowiadam o swojej matce?',
        'Drzwi do kabiny otwiera klucz, który można zbudować. Proszę, wszystko masz. Nawet inżyniera, jeżeli jakiś ocalał.',
        'Uprzedzam: w środku nie ma wyjścia. Jest odpowiedź, a to o wiele mniej praktyczne.',
        'Gdy przyjdzie pora, przynieś klucz na moją stację. Zagramy o drzwi.',
      ],
      reply: {
        prompt: 'Wstaje od stołu wolniej niż zwykle.',
        options: [
          { text: 'Dlaczego właśnie mnie?', favor: 2, answer: 'Proszę zapytać, gdy już otworzysz. Wtedy będzie ci trudniej mnie nienawidzić.' },
          { text: 'Zbuduję ten klucz.', favor: 1, answer: 'Wiem. Czekam na to dłużej, niż ty jedziesz.' },
          { text: 'A jeśli nie chcę wiedzieć?', favor: 1, answer: 'Też tak zacząłem. Na peronie.' },
        ],
      },
    },
  ],

  lines: {
    greet: [
      'Dobry wieczór, Siedemnastko. A może dzień dobry. Po tej stronie szyby to już bez znaczenia.',
      'Proszę nie wstawać. Ja tylko na chwilę, jak zawsze.',
      'Znowu się spotykamy. Mówię tak każdemu, ale tobie mówię to szczerze.',
      'Jak mija podróż? Proszę nie odpowiadać, mam to zapisane.',
      'Kości dobrze dziś spały. Ja gorzej.',
      'Stacja Kości. Proszę przygotować los do kontroli.',
      'Ładnie tu posprzątane. Zostawiłem ci trochę ludzi, widzę, że jeszcze są.',
      'Przyniosłem tylko dwie kości. Uznaj to za moją skromność.',
    ],
    greetHurt: [
      'Czegoś ci brakuje. Nie szkodzi, mam to u siebie, dobrze przechowane.',
      'Widzę, że nosi się ciebie coraz mniej. Praktyczne w podróży.',
      'Jak się goi? Pytam z troską właściciela reszty.',
      'Zostało cię wciąż dość, żeby grać. Sprawdzałem.',
      'Proszę nie patrzeć tak na moją kieszeń. To już nie twoje.',
      'Mówią, że człowiek to coś więcej niż suma części. Zbieram dane.',
    ],
    rollLow: [
      'Tylko tyle? Kości bywają sentymentalne.',
      'Mała liczba. Nie dziękuj, to nie ja.',
      'Ktoś tam u góry ma dobry humor. Albo nikogo tam nie ma.',
      'Prawie nic. Prawie to moje ulubione słowo.',
      'Skromnie. Zostawię ci pozostałych do następnego razu.',
      'Tyle, ile palców potrzeba do trzymania szklanki.',
    ],
    rollMid: [
      'Średnia. Najbardziej przerażająca liczba, jaką znam.',
      'Uczciwy rzut. Zwykle od tego się zaczyna.',
      'Tyle, ile zwykle. Ludzie śpią spokojnie, dopóki liczba jest zwykła.',
      'Ani dobrze, ani źle. Zaraz zobaczysz, jak to wygląda z bliska.',
      'Kości mówią: tyle osób. Nie mówią które. To zostawiam tobie, z grzeczności.',
      'Miara w sam raz. Szyję na miarę od bardzo dawna.',
    ],
    rollHigh: [
      'Och. Proszę spojrzeć. Aż mi niezręcznie.',
      'Dużo. Proszę nie patrzeć na mnie, ja tylko rzucam.',
      'Komplet. Zawsze mnie to wzrusza.',
      'Połowa wagonu, tak na oko. Mam dobre oko. Czyjeś.',
      'Dzisiaj kości są głodne. Proszę im wybaczyć, rosną.',
      'Będzie luźniej w przedziałach.',
    ],
    meatYes: [
      'Mięso? Niech będzie. Ono przynajmniej nie patrzy.',
      'Przyjmuję. Dziś mam ochotę na coś, co nie ma przyszłości.',
      'Dobrze ważone. Ktoś tu uważa na lekcjach.',
      'Zgoda. Ci ludzie będą ci winni życie i nigdy się o tym nie dowiedzą.',
      'Może być. Mięso to jedyna rzecz, która nie prosi mnie o litość.',
      'Schowam je. Proszę nie pytać gdzie.',
    ],
    meatNo: [
      'Nie dzisiaj. Dzisiaj chcę, żeby ktoś wiedział, po co idzie.',
      'Schowaj to. Mięso nie umie się bać.',
      'Nie jestem głodny. Jestem ciekawy.',
      'Propozycja przyjęta do wiadomości i odrzucona.',
      'Kości powiedziały: ludzie. Z kośćmi się nie targuję, ja je tylko noszę.',
      'Miło, że pamiętasz o mnie w kuchni. Poproszę jednak pasażerów.',
    ],
    paid: [
      'Dziękuję. Sprawdzę ich w domu.',
      'Rachunek się zgadza. Jak zawsze u ciebie, to niepokojące.',
      'Ciekawy wybór. Dobrze wiedzieć, kogo się u ciebie nie ceni.',
      'Zapisuję. Mam dla nich miejsce.',
      'Proszę się nie przejmować. Ich bilet i tak był ważny tylko do dziś.',
      'Załatwione. Reszta może znowu zacząć narzekać na przeciągi.',
    ],
    shortPaid: [
      'Za mało. A przecież liczyliśmy razem, palec po palcu.',
      'Zabrakło. Uzupełnię z tego, co pod ręką. Albo z ręki.',
      'Długi spłaca się tym, co jest. Ty jesteś.',
      'Liczba to liczba, Siedemnastko. Ja jej nie wymyśliłem.',
      'Puste siedzenia nie płacą. Płaci ten, kto na nich nie siedzi.',
      'Zaglądam do twojego rachunku. Jest bardzo krótki.',
    ],
    gameInvite: [
      'Schowajmy rachunek. Zagrajmy o coś, co cię obchodzi.',
      'Dzisiaj bez daniny. Dzisiaj bez siatki.',
      'Znam grę, która skończy się źle dla jednego z nas. Proszę zgadnąć.',
      'Usiądź. Stół jest ciepły, ktoś właśnie z niego zszedł.',
      'Nudzi mnie liczenie. Zagramy. To nie było pytanie.',
      'Losy innych już znam. Pokaż, co masz w swoim.',
    ],
    win: [
      'No proszę. Los stoi dziś po twojej stronie. Porozmawiam z nim.',
      'Wygrana. Proszę ją obejrzeć dokładnie, rzadko je wydaję.',
      'Dobrze. Bardzo dobrze. Zapamiętam tę minę.',
      'Masz szczęście. To jedyna rzecz, której nie umiem ci zabrać, dopóki jej nie stracisz.',
      'Zostawiam cię w całości. Tym razem.',
      'Przegrałem z godnością. Ćwiczyłem to wiele wieków.',
    ],
    lose: [
      'Och, proszę nie robić takiej miny. Ta akurat mi się przyda.',
      'Uczciwie przegrane. Uczciwie odebrane.',
      'Szkoda. Naprawdę. Mam ostatnio słabość do żałowania.',
      'Stawka przechodzi na mnie. Proszę nie ruszać się przez chwilę.',
      'Los się nie myli. Myli się tylko ten, kto na niego liczy.',
      'Trzymaj się poręczy. Tam, gdzie jeszcze możesz.',
    ],
    stake: {
      limb: [
        'Stawką jest kawałek ciebie, który lubisz wyciągać do ludzi.',
        'Zagramy o coś, czym można pomachać na pożegnanie.',
        'Postawmy kończynę. Masz kilka, ja mam kolekcję.',
        'Mała stawka, coś z brzegu. Z twojego brzegu.',
      ],
      train: [
        'Zagramy o kawałek tego pociągu. On i tak nie jest twój, ale wiem, jak ci na nim zależy.',
        'Postawmy coś, co trzyma ten wagon w całości.',
        'Pociąg ma wiele części. Jedna więcej czy mniej, kto to policzy. Ja to policzę.',
        'Stawką jest twoja robota. To, co w pocie czoła przykręcone.',
      ],
      innards: [
        'Dziś zagramy o coś z wewnątrz. Spokojnie, resztę zostawię na miejscu.',
        'Zawsze mnie ciekawiło, co trzymasz w środku.',
        'Stawką jest organ. Wybiorę taki, bez którego da się dojechać. Prawie.',
        'Postaw coś miękkiego. Kości lubią grać o miękkie.',
      ],
      life: [
        'Dziś stawiamy całość. Bez reszty.',
        'Jedno życie. Twoje. Masz ich więcej, niż przypuszczasz, i mniej, niż by się chciało.',
        'Zagramy o to, czy wstaniesz z tego siedzenia.',
        'Stawką jesteś ty. Wreszcie poważna rozmowa.',
      ],
    },
    traitor: [
      'Jeden z twoich małych przyjaciół dał mi znać, co masz w kieszeniach.',
      'Album to kruchy przedmiot. Ktoś z niego do mnie napisał.',
      'Mam donos. Ładnie napisany, twoim własnym atramentem.',
      'Ktoś na tym zdjęciu już dawno nie jest tym, kogo fotografowano.',
      'Trzeba było przyglądać się zdjęciom.',
      'Zdrada to taka ludzka forma rachunkowości. Szanuję.',
    ],
    rescue: [
      'Sprytne. Przygotowanie to forma tchórzostwa, którą najbardziej cenię.',
      'Odsprzedaję po cenie surowca. Proszę, jeszcze ciepłe.',
      'No dobrze. Założysz z powrotem. Ja i tak już wiem, jak smakuje.',
      'Odratowane. Rzadko to widuję, zwykle na tym etapie ludzie krzyczą.',
      'Wraca do właściciela. Proszę o tym pamiętać, kiedy będę się upominać.',
      'Zapobiegliwość. Prawie mnie wzruszasz.',
    ],
    finalInvite: [
      'Widzę klucz. Proszę nie udawać, że to przypadek. Zagrajmy o drzwi.',
      'Znasz wszystkie moje historie. Została ostatnia. Tej nie opowiem, tę trzeba wygrać.',
      'Za tymi drzwiami siedzi odpowiedź, której nie chcesz. Mimo to zapraszam.',
      'Kilka rozdań. Stawką jesteś ty, nagrodą jest coś gorszego.',
      'Od dawna czekam, aż ktoś spróbuje. Ty próbujesz najładniej.',
      'Proszę odsunąć wszystko ze stołu. Dzisiaj nic innego się nie liczy.',
    ],
  },

  black: {
    vanish: [
      'Gdy światło wraca, kilka siedzeń jest pustych i jeszcze ciepłych.',
      'Nikt nie krzyknął. Został kapelusz, otwarta książka, niedopita herbata.',
      'Liczysz głowy. Liczysz jeszcze raz. Ktoś obok mówi, że tam nikt nie siedział.',
      'Drzwi się nie otwierały. Mimo to jest was mniej.',
      'Ciepłe odciski na siedzeniach bledną bardzo szybko.',
      'Bilety tych, których nie ma, leżą równo ułożone na podłodze.',
    ],
    appear: [
      'Ktoś siedzi tam, gdzie przed chwilą nikogo nie było, i ma bilet z jutrzejszą datą.',
      'Nowi pasażerowie patrzą w okno z miną ludzi, którzy jadą tu od lat.',
      'Przy drzwiach stoi ktoś ociekający wodą, chociaż nigdzie nie padało.',
      'Na wolnych miejscach pojawiły się płaszcze, a chwilę później ich właściciele.',
      'Ktoś nowy pyta, czy to już jego stacja. Ma akcent z kraju, którego nie ma.',
      'Nowa twarz uśmiecha się do ciebie, jakbyście się znali.',
    ],
    changed: [
      'Kobieta spod okna ma inny szalik. Upiera się, że nosi go od lat.',
      'Chłopak z czwartego rzędu jest nagle o dziesięć lat starszy i niczego nie zauważa.',
      'Komuś zmienił się kolor płaszcza. Komuś zniknęły okulary, a ślady po nich zostały.',
      'Mężczyzna naprzeciwko ma wąsy. Przed chwilą ich nie miał. Przed chwilą pewnie też tak mówił.',
      'Starsza pani czyta teraz lewą ręką.',
      'Ktoś ma na sobie płaszcz osoby, która przed chwilą zniknęła.',
    ],
    traitorHint: [
      'Zwierzę warczy cicho w stronę albumu.',
      'Jedna z fotografii wygląda inaczej, niż ją pamiętasz.',
      'Album jest cięższy o kilka gramów.',
      'Jeden z twoich małych pracowników unika twojego wzroku.',
      'Ktoś ze zdjęcia poprawia kołnierz, kiedy się odwracasz.',
      'Zdjęcia w albumie szepczą i cichną, gdy go otwierasz.',
    ],
  },

  death: {
    life: [
      'Kości zatrzymują się. Ty także.',
      'Demon zamyka notes. Słyszysz to jeszcze.',
      'Ostatnia rzecz, jaką widzisz, to dzień i noc przemykające przez okno. Zdążasz policzyć trzy.',
      'Światło w wagonie jest bardzo ciepłe, a potem nie ma wagonu.',
      'Stawka przechodzi na drugą stronę stołu. Ty razem z nią.',
      '„Do zobaczenia”, mówi demon, i to jedyna obietnica, jakiej zawsze dotrzymuje.',
    ],
    tribute: [
      'Rachunek okazuje się dłuższy niż ty.',
      'Demon sprawdza puste siedzenia, potem sprawdza ciebie. Wystarczy.',
      'Nie ma już kim zapłacić, więc płacisz sobą.',
      'Zabrakło jednego. Zawsze jest jeden, który akurat się znajdzie.',
      'Kości mówią liczbę. Wagon jest pusty. Ty jesteś pozycją ostatnią.',
      'Pociąg jedzie dalej. Dla niego to niewielka różnica.',
    ],
  },

  ending: {
    pages: [
      { title: 'Klucz', text: 'Demon odkłada kości i nic nie mówi, co samo w sobie jest niepokojące. Idziesz przez cały skład. Pasażerowie nie podnoszą wzroku. Klucz wchodzi w zamek tak łatwo, jakby od zawsze był częścią tych drzwi.' },
      { title: 'Kabina', text: 'Kabina jest mała i pachnie herbatą. Na pulpicie stoi szklanka w metalowym koszyku. Ściany oklejone są rozkładem jazdy, pisanym ręcznie, na tysiącach kartek. Ostatnia pozycja na każdej to 4:12. Na fotelu ktoś siedzi tyłem do ciebie i stuka palcami w pulpit. Trzy szybkie, dwa wolne.' },
      { title: 'Zmiana', text: '„Już koniec zmiany?”, pyta ta osoba, nie odwracając głowy. „Mówili, że do czwartej dwanaście. Jeszcze minuta”. Nad szybą wisi zegar. Wskazuje 4:11. Długo patrzysz na sekundnik. Nie rusza się. Za szybą mija kilka tysięcy stacji.' },
      { title: 'Doba', text: '„Jadę tu najwyżej od rana”, ciągnie głos. „Dziwnie szybko się ściemnia, a potem jasno. Pewnie przez te chmury”. Ten głos jest zmęczony w sposób, który nie mieści się w jednym dniu. Po tamtej stronie mija doba. Tutaj pięćset godzin. I znów ta sama doba. Nikt nigdy tego tutaj nie powiedział.' },
      { title: 'Twarz', text: 'Ta osoba wreszcie się odwraca. Uprzejmie, jak przy kimś, kto wszedł nie w porę. Ma twoje usta, twoje czoło, tę samą zmarszczkę nad lewą brwią. Na dłoni, którą trzyma na dźwigni, ma ślady atramentu. Patrzy na ciebie i niczego nie rozpoznaje. „Proszę wrócić na miejsce”, mówi twój głos.' },
      { title: 'Czterysta światów', text: '„Czterysta światów”, mówi demon za twoimi plecami. Stoi w drzwiach i jest mniejszy, niż się wydawało. Nie uśmiecha się. „Szukałem tej twarzy w czterystu światach. Znalazłem ją dwa razy. Raz przy pulpicie. Raz na siedzeniu numer siedemnaście”. Bierze oddech, który nie jest mu potrzebny. „Ta osoba nigdy nie wróciła z pierwszego przejazdu. Tunel zatrzymał ją tam, gdzie sam się zapętlił. Nie umiem jej wyciągnąć. Umiem tylko sprawić, żeby pociąg jechał dalej”.' },
      { title: 'Dlaczego ty', text: '„Każdą historię opowiadałem tobie”, mówi demon. „Zwykle mówię po to, żeby ktoś się bał. Tobie mówiłem, żeby ktoś z tą twarzą to usłyszał. Wiem, że to nie ty. Znam różnicę, proszę nie myśleć inaczej. Ta przy pulpicie nie umie słuchać, bo wciąż trwa jej czwarta jedenaście”.' },
      { title: 'Hamulec', text: 'Na pulpicie jest hamulec bezpieczeństwa. Kładziesz na nim rękę. Demon nie robi nic, żeby cię powstrzymać, i to przeraża najbardziej. Ciągniesz. Dźwignia przesuwa się o szerokość paznokcia. Pierwszy raz od początku świata koła zgrzytają. W całym składzie pasażerowie podnoszą głowy. Sekundnik nad szybą drga i zatrzymuje się znowu.' },
      { title: 'Miejsce 17', text: 'Budzisz się na swoim siedzeniu. Jest ciepłe. W kieszeni masz bilet, a na nim po raz pierwszy coś wpisano. Ważny do: 4:12. Za oknem mija dzień i noc. Teraz już wiesz, kto nie może iść spać.' },
    ],
    teaser: [
      'Koniec części pierwszej.',
      'Dźwignia ustąpiła o szerokość paznokcia. Demon tego nie zapomni.',
      'Część druga: Czwarta dwanaście.',
      'Pociąg wciąż jedzie. Od teraz jedziesz w nim z kluczem do kabiny.',
    ],
  },
};
