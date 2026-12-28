# Maria

Describe what your experience has taught you, check it on your cases, apply it to all the others.

Maria imports your data, combines weighted indicators, ranks the profiles, explains every score and adjusts the weights to the cases you know. Everything happens on your machine. It is written in [Hesychia](https://github.com/The-Hesychia-language/Hesychia).

**Status:** the engine, the local web page and the local model work. It runs on a Mac with 8 GB of memory and Qwen3 4B; the tests run on Linux.

## Open Maria

With [Hesychia](https://github.com/The-Hesychia-language/Hesychia#install) v0.2.8 or newer:

```sh
git clone https://github.com/Data-AI-tools/Maria.git && cd Maria && hsy run
```

The page opens at http://127.0.0.1:4747/. Next time, `hsy run` in this folder is enough; `git pull` first gets the latest Maria.

Until v0.2.8 is released, build Hesychia from its sources: in a copy of its repository, `HESYCHIA_FROM_SOURCE=1 ./install.sh`.

This builds Maria for speed (`release = true` in `hesychia.toml`): a debug build, `hsy run --debug`, answers questions about six times slower.

Words after `--` go to Maria: `hsy run -- --port 5000`, or `--no-browser` to not open the browser. `hsy build` gives the program in `target/release/`.

Maria stops by itself a few seconds after you close its last tab, and frees the memory of the model. If the model is still answering, Maria finishes that answer first; if it is only getting ready, it goes on next time. If the browser crashes, press Ctrl-C in the terminal.

Maria reads CSV files, and SQL exports written with `INSERT` or, as PostgreSQL does, with `COPY`.

She compares and explains; she does not correct your data. A cell she cannot read, or an end before its start, is left out of the calculation, and she says how many. To clean files or add columns first, use [Joseph](https://github.com/Data-AI-tools/Joseph) or any other tool, then import what it exports.

“Export”, under a dataset, gives back Maria's copy: one CSV file per table.

Import your files, add the two chains in `examples/` (the smaller one, `rushed-review.json`, first), then follow the buttons. Both examples expect the tables `users` and `evaluations`. Options has a night mode, with a black page. The page is only visible from your computer, loads nothing from the internet and refuses requests from other sites.

To run Maria in containers, with her model and everything she needs, use [Cephas](https://github.com/Data-AI-tools/Cephas).

## Choose a local model

Without a model, the page answers clicks, “Why” followed by a profile, and “Who stands out?”. With a model, it understands free questions and creates a chain from your sentences.

1. Download [Qwen3-4B-Q4_K_M.gguf](https://huggingface.co/unsloth/Qwen3-4B-GGUF/resolve/main/Qwen3-4B-Q4_K_M.gguf) (2.5 GB, Apache 2.0 licence). It should fit on a computer with 8 GB of memory.
2. In the page: Options, “Choose a model”, then open the folder where it is.
3. The model reads its instructions: “The model is getting ready, please wait...” shows in the question field, which opens when it is done. This is slow, but it happens only once: the result is kept in `~/.maria/model`. Meanwhile, everything else works. Each time Maria opens, the model is loaded at once, so that the first message does not wait for it.

Maria also reads other Mistral, Llama and Qwen models in GGUF format. Results on 48 English sentences that were not used to write the instructions, with the same method in llama.cpp:

| Model | Size | Requests sorted correctly | Signs sorted correctly |
| --- | --- | --- | --- |
| Qwen3 4B, Q4_K_M | 2.5 GB | 23 of 27 | 18 of 21 |
| Mistral 7B Instruct v0.3, Q4_K_M | 4.4 GB | 23 of 27 | 18 of 21 |
| Qwen2.5 1.5B, Q4_K_M | 1.1 GB | 18 of 27 | 17 of 21 |

The instructions are in English. On 48 similar sentences typed in French, Qwen3 4B sorts 20 of 27 requests and 19 of 21 signs correctly. Maria always answers in English.

These figures date from the first version of the instructions. With the current ones, Qwen3 4B sorts 84 of 92 requests correctly, and 104 of 112 answers given in the middle of a conversation; some of these sentences were used to adjust the instructions.

When Maria gets a request wrong, rephrase it or use the buttons.

The model calculates nothing and writes nothing. It sorts: what a question asks, what an answer does (describe, ask, correct, stop...), what kind of measure a sign needs (duration, count, grade...), and whether the sign means “high” or “low”. For an idea you picked, it says which way it counts for what you look for. The code finds the names, picks the measure closest to your words and does all the calculations.

To create a chain, tell Maria who or what you want to find, then each sign, one after the other. You can ask a question, take something back or stop at any moment: she answers and the conversation goes on. Say no when you have nothing to add, and she shows the chain; if nothing comes to mind, ask her: she gives numbered ideas from your data, and you answer with the numbers you like, such as “1 and 3” or “all but 2”. Each line says in one sentence what is compared; you can change the measure or the direction, remove the line, or go on talking to add another. Nothing is saved until you agree.

## Where your data is

The data is copied into `~/.maria` (or `MARIA_HOME`): one folder of CSV files per dataset in `data`, the chains in `chains.json`, your opinions in `cases.json`.

## How the score is calculated

1. Each sign gives one number per profile: an average, a duration, a share, a reciprocity...
2. The reference average is winsorized: the most extreme 5% of profiles on each side are brought back to a limit.
3. The gap to this average is counted in standard deviations, so that signs in different units can be added, and capped at 3 per link.
4. The score is the weighted average of these gaps. Weak, normal and strong are worth 1, 2 and 4.

The percentages shown are the gaps to the average; they explain the score but do not calculate it. A sign needs three rows per profile, otherwise it does not count. A negative duration is left out, and Maria says so.

## How the calibration is checked

At least three yes and three no are needed. Maria sets aside one yes and one no, adjusts the weights on the other cases, then looks whether the yes comes ahead of the no. It does this again for every pair, 200 at most. It only suggests new weights if they do better than yours on these cases set aside.

## Write a chain

See `examples/`. A link holds a sign (`sign`) or the name of another chain (`chain`).

| Field of a sign | Meaning |
| --- | --- |
| `table`, `link` | The table measured, and its column that names the profile |
| `measure` | `count`, `sum`, `mean`, `median`, `min`, `max`, `share`, `distinct`, `concentration`, `reciprocity` |
| `column` | The column measured |
| `until` | With two dates: measures the minutes from `column` to `until` |
| `within` | Compares each row with the average of the rows with the same value, for example the same project |
| `keep` | Conditions on the rows to keep |
| `matching` | For `share`: the condition counted |
| `minimum` | Number of rows required per profile, 3 by default |

A condition has a `column`, a `test` (`equal`, `different`, `above`, `below`, `empty`, `filled`) and a `value`.

## Check

```sh
hsy test                    # the tests of the engine
tests/page.sh valgrind      # a session in the page, mistakes included, without any leak; needs python3
tests/page.sh asan          # the same session with AddressSanitizer and UBSan
```

Add a `.sql` file to `tests/page.sh valgrind` to play the examples on real sizes.
