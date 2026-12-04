# Checks each public demo fixture against its bundled fictional PDF. A
# mismatch fails the build, so a deploy can never serve stale sample text.
FROM node:24.13.0-alpine AS demo-fixture
WORKDIR /src
COPY services/report_ai/demo_samples/package.json services/report_ai/demo_samples/package-lock.json ./services/report_ai/demo_samples/
RUN npm ci --prefix services/report_ai/demo_samples --ignore-scripts --omit=optional --no-audit --no-fund
COPY services/report_ai/demo_samples/ ./services/report_ai/demo_samples/
COPY tools/generate_demo_sample.mjs ./tools/
RUN node tools/generate_demo_sample.mjs --check && \
    mkdir /verified && cp services/report_ai/demo_samples/sample_report.mjs /verified/ && \
    for pdf in services/report_ai/demo_samples/*.pdf; do cp "${pdf%.pdf}.json" /verified/; done

# Checks every verified demo document against its recorded fingerprint and
# frozen wording, so the registry the gateway trusts matches the issued PDFs.
FROM node:24.13.0-alpine AS verified-registry
WORKDIR /src
COPY services/report_ai/verified_documents.mjs services/report_ai/assistant.mjs services/report_ai/assistant_guard.mjs services/report_ai/medical_policy.mjs services/report_ai/document_assistant.mjs ./services/report_ai/
COPY services/report_ai/verified_documents/ ./services/report_ai/verified_documents/
COPY services/shared_api/ai.mjs ./services/shared_api/
COPY tools/verified_documents.mjs ./tools/
RUN node tools/verified_documents.mjs --check && mkdir /registry && cp services/report_ai/verified_documents/documents.json /registry/

FROM node:24.13.0-alpine
WORKDIR /app
COPY --chown=node:node services/report_ai/server.mjs services/report_ai/assistant.mjs services/report_ai/medical_policy.mjs services/report_ai/config.mjs services/report_ai/demo_sample.mjs services/report_ai/in_app_assistant.mjs services/report_ai/assistant_guard.mjs services/report_ai/knowledge.mjs services/report_ai/document_assistant.mjs services/report_ai/verified_documents.mjs ./report_ai/
# The assistant's knowledge base, the same file the app bundles.
COPY --chown=node:node assets/ai/myhealth_ai_knowledge.json ./assets/ai/
COPY --chown=node:node --from=demo-fixture /verified/ ./report_ai/demo_samples/
COPY --chown=node:node services/shared_api/ai.mjs ./shared_api/
# The trusted registry of MyHealth-issued documents (fingerprints and frozen content).
COPY --chown=node:node --from=verified-registry /registry/ ./report_ai/verified_documents/
USER node
ENV HOST=0.0.0.0 PORT=8790 REPORT_AI_REQUIRE_PROVIDER=true
EXPOSE 8790
CMD ["node", "report_ai/server.mjs"]
