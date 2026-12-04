import hashlib
import tempfile
from pathlib import Path
import unittest
import contract

S = "1" * 40
C = "2" * 40
H = "3" * 64


class ContractTests(unittest.TestCase):
    def test_only_approved_exact_plans(self):
        data = dict(stage="Inner", approved=True, source=S, producerCommit=C,
                    sourceRef="dot/review", upstream={})
        self.assertEqual(contract.plan("Inner", data), data)
        for patch in (
            dict(approved=False), dict(approved="true"), dict(source="bad"),
            dict(sourceRef="-bad"), dict(sourceRef="dot//bad"), dict(stage="Outer"),
            dict(upstream={"wrong":{}}), dict(unknown=1),
        ):
            with self.subTest(patch=patch), self.assertRaises(ValueError):
                contract.plan("Inner", data | patch)

    def test_exact_cross_stage_digests(self):
        pins = {x + ".gpg": H for x in contract.FILES["Inner"]}
        data = dict(stage="CheckoutHost", approved=True, source=S, producerCommit=C,
                    sourceRef="dot/review", upstream={"Inner": dict(
                    run=1, workflow=2, commit=C, ciphertext=pins)})
        self.assertEqual(contract.plan("CheckoutHost", data), data)
        data["upstream"]["Inner"]["ciphertext"] = {"arbitrary.exe.gpg": H}
        with self.assertRaises(ValueError):
            contract.plan("CheckoutHost", data)

    def test_exact_regular_ciphertext_and_digest(self):
        with tempfile.TemporaryDirectory() as directory:
            folder = Path(directory)
            name = "input.gpg"
            content = b"synth ciphertext"
            (folder / name).write_bytes(content)
            pins = {name: hashlib.sha256(content).hexdigest()}
            contract.check_ciphertext(folder, pins)
            with self.assertRaises(ValueError):
                contract.check_ciphertext(folder, {name: H})
            (folder / "extra.gpg").touch()
            with self.assertRaises(ValueError):
                contract.check_ciphertext(folder, pins)

    def test_draft_is_disabled_and_pe_only(self):
        with tempfile.TemporaryDirectory() as directory:
            folder = Path(directory)
            binary = folder / "StillDockCheckout.exe"
            binary.write_bytes(b"MZ" + bytes(58) + (64).to_bytes(4, "little") + b"PE\0\0")
            result = contract.executable_pins("CheckoutHost", folder, S)
            self.assertFalse(result["approved"])
            self.assertEqual(set(result["files"]), {binary.name})
            binary.write_bytes(b"synthetic wrong format")
            with self.assertRaises(ValueError):
                contract.executable_pins("CheckoutHost", folder, S)

    def test_json_duplicate_key_rejected(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "plan.json"
            path.write_text('{"stage":"Inner","stage":"Outer"}')
            with self.assertRaises(ValueError):
                contract.load(path)


if __name__ == "__main__":
    unittest.main(verbosity=2)
