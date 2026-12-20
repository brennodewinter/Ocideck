package api

import (
	"context"
	"crypto/sha256"
	"io"
	"log/slog"
	"net/http/httptest"
	"os"
	"os/exec"
	"regexp"
	"testing"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"pawprint.vigilis.online/brenno/ociserve/internal/auth"
	"pawprint.vigilis.online/brenno/ociserve/internal/auth/bff"
	"pawprint.vigilis.online/brenno/ociserve/internal/auth/session"
	"pawprint.vigilis.online/brenno/ociserve/internal/domain/audit"
	"pawprint.vigilis.online/brenno/ociserve/internal/domain/email"
	"pawprint.vigilis.online/brenno/ociserve/internal/domain/learning"
	"pawprint.vigilis.online/brenno/ociserve/internal/domain/organization"
	"pawprint.vigilis.online/brenno/ociserve/internal/platform/blob"
	"pawprint.vigilis.online/brenno/ociserve/internal/platform/config"
	appcrypto "pawprint.vigilis.online/brenno/ociserve/internal/platform/crypto"
	"pawprint.vigilis.online/brenno/ociserve/internal/platform/database"
	"pawprint.vigilis.online/brenno/ociserve/internal/platform/httpapi"
)

func TestFilesJourney(t *testing.T) {
	ctx := t.Context()
	db := database.AcquireTestDB(t)
	pool := func(dsn string) *pgxpool.Pool {
		t.Helper()
		p, err := pgxpool.New(ctx, dsn)
		if err != nil {
			t.Fatal(err)
		}
		t.Cleanup(p.Close)
		return p
	}
	app := pool(db.RuntimeDSN(t))
	store, err := blob.NewFilesystemStore(t.TempDir(), 1<<20)
	if err != nil {
		t.Fatal(err)
	}
	p := newMockOIDCProviderForAPI(t, "keiko-web", "owner")
	server := httptest.NewUnstartedServer(nil)
	origin := "https://" + server.Listener.Addr().String()
	const content = "# Werkboek test — ideeën\n\nEen Œuvre voor het café.\n"
	hash, size, err := store.Put(ctx, []byte(content), "text/markdown")
	if err != nil {
		t.Fatal(err)
	}
	key := sha256.Sum256([]byte("test file share encryption key"))
	cipher, err := appcrypto.NewCipher([]appcrypto.Key{{Version: 1, Bytes: key[:]}})
	if err != nil {
		t.Fatal(err)
	}
	sealer, err := email.NewFileShareCodeSealer(key[:])
	if err != nil {
		t.Fatal(err)
	}
	h := &Handler{cfg: config.Config{CanonicalOrigin: origin},
		blobStore: store, orgRepo: organization.NewRepository(app), smtpRepo: email.NewSMTPSettingsRepository(app, cipher),
		auditRepo: audit.NewRepository(app)}
	h.cfg.BFF = config.BFFConfig{Enabled: true, AppOrigin: origin, CookieName: "ociserve_sess", SessionIdleTimeout: 30 * time.Minute, SessionAbsoluteTimeout: time.Hour}
	repo := session.NewRepository(app)
	web, err := bff.NewHandler(ctx, config.OIDCConfig{Issuer: p.issuer, WebClientID: p.clientID}, h.cfg.BFF, origin, repo, cipher, time.Now, slog.New(slog.DiscardHandler))
	if err != nil {
		t.Fatal(err)
	}
	h.SetBFF(web, repo)
	h.SetLearning(learning.NewRepository())
	if err := h.SetFileShareCodes(key[:], sealer); err != nil {
		t.Fatal(err)
	}
	routes := h.Routes(&auth.FakeVerifier{Token: "fixture", Claims: auth.Claims{Issuer: "https://id.test", Subject: "owner"}})

	logger := slog.New(slog.DiscardHandler)
	routes = httpapi.New(config.HTTPConfig{MaxRequestBodyBytes: 2 << 20}, logger, nil, routes).Handler()
	dbExec := func(statement string, args ...any) {
		t.Helper()
		if _, err := db.Pool.Exec(ctx, statement, args...); err != nil {
			t.Fatal(err)
		}
	}
	orgID, owner, folderID, fileID := intakeTestID(t), intakeTestID(t), intakeTestID(t), intakeTestID(t)
	dbExec(`INSERT INTO organizations (id,slug,display_name) VALUES($1,'file-share','Studio Noord')`, orgID)
	dbExec(`INSERT INTO accounts (id,oidc_subject,oidc_issuer) VALUES($1,'owner',$2)`, owner, p.issuer)
	dbExec(`INSERT INTO memberships (id,organization_id,account_id,role) VALUES($1,$2,$3,'owner')`, intakeTestID(t), orgID, owner)
	dbExec(`INSERT INTO organization_assets (organization_id, hash, size, content_type) VALUES ($1,$2,$3,'text/markdown')`, orgID, hash, size)
	dbExec(`INSERT INTO organization_webdav_files (organization_id,id,name) VALUES($1,$2,'Lesmateriaal')`, orgID, folderID)
	dbExec(`INSERT INTO organization_webdav_files (organization_id,id,parent_id,depth,name,hash) VALUES($1,$2,$3,2,'Werkboek.md',$4)`, orgID, fileID, folderID, hash)

	const slides = "---\nmarp: true\ntitle: Proefpresentatie\n---\n# Proefpresentatie\n\n---\n\n# Tweede dia\n"
	deckID := intakeTestID(t)
	deckHash, deckSize, err := store.Put(ctx, []byte(slides), "text/markdown")
	if err != nil {
		t.Fatal(err)
	}
	dbExec(`INSERT INTO organization_assets (organization_id, hash, size, content_type) VALUES ($1,$2,$3,'text/markdown')`, orgID, deckHash, deckSize)
	dbExec(`INSERT INTO organization_webdav_files (organization_id,id,parent_id,depth,name,hash) VALUES($1,$2,$3,2,'Presentatie.md',$4)`, orgID, deckID, folderID, deckHash)
	dbExec(`UPDATE organization_webdav_files SET owner_id=$1 WHERE organization_id=$2`, owner, orgID)
	relayID := intakeTestID(t)
	h.cfg.BFF.FilesSMTPOrganizationID = relayID
	dbExec(`INSERT INTO organizations (id,slug,display_name) VALUES($1,'trusted-mailer','Mail')`, relayID)
	if err := h.orgRepo.WithOrgTx(ctx, relayID, func(tx pgx.Tx) error {
		if err := h.smtpRepo.Upsert(ctx, tx, relayID, email.SMTPSettings{
			Host: "smtp.example.test", Port: 587, Username: "fixture", From: "from@example.test",
			StartTLS: true, Password: "smtp-fixture",
		}, false); err != nil {
			return err
		}
		return h.smtpRepo.MarkVerified(ctx, tx, relayID)
	}); err != nil {
		t.Fatal(err)
	}
	capture := editorialCodeMailCapture{messages: make(chan email.EnqueueRequest, 16)}
	worker := email.NewWorker(email.NewRepository(pool(db.WorkerDSN(t))), nil, logger, time.Millisecond, time.Minute)
	worker.SetFileShareCodeSealer(sealer, func(id string) (email.Sender, error) {
		if id != relayID {
			return nil, email.ErrSMTPNotConfigured
		}
		return capture, nil
	})
	workerCtx, cancel := context.WithCancel(ctx)
	done := make(chan struct{})
	go func() { defer close(done); worker.Run(workerCtx) }()
	defer func() { cancel(); <-done }()

	server.Config.Handler = routes
	server.EnableHTTP2 = true
	server.StartTLS()
	defer server.Close()

	script := os.Getenv("JOURNEY_SCRIPT")
	cmdCtx, cancelTest := context.WithTimeout(ctx, 4*time.Minute)
	defer cancelTest()
	command := exec.CommandContext(cmdCtx, "node", script, origin, p.issuer, orgID, fileID, content, deckID, folderID)

	command.Stdout = os.Stdout
	command.Stderr = os.Stderr
	input, pipeErr := command.StdinPipe()
	if pipeErr != nil {
		t.Fatal(pipeErr)
	}
	defer input.Close()
	if err := command.Start(); err != nil {
		t.Fatal(err)
	}
	finished := make(chan error, 1)
	go func() { finished <- command.Wait() }()
	for {
		select {
		case msg := <-capture.messages:
			code := regexp.MustCompile(`[0-9]{6}`).FindString(msg.Body)
			if len(code) > 0 {
				if _, err := io.WriteString(input, code+"\n"); err != nil {
					t.Fatal(err)
				}
			}
		case err := <-finished:
			if err != nil {
				t.Fatal(err)
			}
			return
		}
	}
}
