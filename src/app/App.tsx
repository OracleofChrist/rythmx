import { useEffect, useMemo, useState } from "react";
import { evaluate, type EngineResult, type Tone } from "../engine";
import { CardForm, defaultForm, toEngineInput, type FormState } from "./CardForm";
import { VerdictScreen } from "./VerdictScreen";
import { load, save } from "./storage";

interface Saved {
  form: FormState;
  tone: Tone;
}

export function App() {
  const [saved, setSaved] = useState<Saved>(() => load<Saved>({ form: defaultForm(), tone: "gentle" }));
  const [result, setResult] = useState<EngineResult | null>(null);

  useEffect(() => save(saved), [saved]);

  const input = useMemo(() => toEngineInput(saved.form), [saved.form]);

  return (
    <div className="app">
      <header className="top">
        <div className="brand">
          RYTHMX <span className="tag">draft</span>
        </div>
        <div className="sub">Check a setup against your Rulebook</div>
      </header>

      {result ? (
        <VerdictScreen
          card={input.card}
          result={result}
          tone={saved.tone}
          onTone={(tone) => setSaved({ ...saved, tone })}
          onBack={() => setResult(null)}
        />
      ) : (
        <CardForm
          form={saved.form}
          onChange={(form) => setSaved({ ...saved, form })}
          onCheck={() => {
            window.scrollTo(0, 0);
            setResult(evaluate(toEngineInput(saved.form)));
          }}
        />
      )}

      <footer className="foot">
        Not an auto-trader. No profit claim. Nothing here is validated. You place every order yourself.
      </footer>
    </div>
  );
}
