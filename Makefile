MODULES := gcp-gke-zero-trust gcp-ai-gpu-pool gcp-finops-foundation aws-eks-zero-trust

.PHONY: fmt fmt-check validate test clean

fmt:
	terraform fmt -recursive .

fmt-check:
	terraform fmt -check -recursive -diff .

validate:
	@for m in $(MODULES); do \
		echo "==> Validating modules/$$m"; \
		(cd modules/$$m && terraform init -backend=false -input=false >/dev/null && terraform validate); \
	done

test:
	@for m in $(MODULES); do \
		echo "==> Testing modules/$$m"; \
		(cd modules/$$m && terraform init -backend=false -input=false >/dev/null && terraform test); \
	done

clean:
	find . -type d -name ".terraform" -prune -exec rm -rf {} +
	find . -type f -name ".terraform.lock.hcl" -delete
