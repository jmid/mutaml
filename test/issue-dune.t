Keep each module's metadata in the target Dune already tracks. Both
modules can be built in parallel, with sandboxing enabled.

  $ echo '(lang dune 3.22)' > dune-project
  $ mkdir src
  $ cat > src/dune <<'END'
  > (executable
  >  (name main)
  >  (instrumentation (backend mutaml -mutaml-embed -mut-rate 100)))
  > END
  $ echo 'let x = 1' > src/a.ml
  $ echo 'let y = 2' > src/b.ml
  $ echo 'let () = assert (A.x = 1 && B.y = 2)' > src/main.ml
  $ build () { dune build -j2 --sandbox=copy --instrument-with mutaml src/main.exe > build.log 2>&1 || { cat build.log; return 1; }; }
  $ run () { mutaml-runner --pp src/a.pp.ml --pp src/b.pp.ml _build/default/src/main.exe; }
  $ build
  $ run
  Testing mutant src/a:0 ... failed
  Testing mutant src/b:0 ... failed
  Writing report data to mutaml-report.json

Rebuilding without changes should not need to rerun the preprocessor.

  $ cp mutaml-report.json first.json
  $ build
  $ run
  Testing mutant src/a:0 ... failed
  Testing mutant src/b:0 ... failed
  Writing report data to mutaml-report.json
  $ cmp first.json mutaml-report.json

Changing only A must keep B's mutations and replace A's old ones.

  $ echo 'let x = (1, 3) |> fst' > src/a.ml
  $ build
  $ run
  Testing mutant src/a:0 ... failed
  Testing mutant src/a:1 ... passed
  Testing mutant src/b:0 ... failed
  Writing report data to mutaml-report.json

The runner still honors the selected build context and module.

  $ mutaml-runner --build-context _build/default/src --pp b.pp.ml _build/default/src/main.exe
  Testing mutant src/b:0 ... failed
  Writing report data to mutaml-report.json
  $ mutaml-runner --muts a.muts --pp src/a.pp.ml true
  Cannot combine --muts and --pp
  [1]
  $ mutaml-runner --pp src/a.pp.ml --pp src/a.pp.ml true
  Multiple --pp files refer to the same module
  [1]

A target built without embedding must not silently fall back to old data.

  $ sed 's/ -mutaml-embed//' src/dune > src/dune.new
  $ mv src/dune.new src/dune
  $ build
  $ mutaml-runner --pp src/a.pp.ml true
  Could not read src/a.pp.ml - No embedded mutations. Build with -mutaml-embed
  [1]
