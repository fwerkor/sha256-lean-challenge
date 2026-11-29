.PHONY: verify self-test
verify:
	python3 verify.py
self-test:
	python3 verify.py --self-test
