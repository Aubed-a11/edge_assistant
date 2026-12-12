import importlib, shutil, sys

print(f"Python : {sys.version.split()[0]} ({sys.executable})")
for pkg in ["numpy", "torch", "transformers", "gguf", "sentencepiece", "huggingface_hub", "dotenv"]:
    try:
        mod = importlib.import_module(pkg)
        print(f"[OK]     {pkg:<16} {getattr(mod, '__version__', '')}")
    except ImportError:
        print(f"[ABSENT] {pkg}")
for cmd in ["hf", "llama-quantize", "llama-perplexity", "llama-imatrix"]:
    print(f"[{'OK' if shutil.which(cmd) else 'ABSENT'}] commande {cmd}")
