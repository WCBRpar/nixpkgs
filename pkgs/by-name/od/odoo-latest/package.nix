{
  lib,
  fetchzip,
  python312,
  rtlcss,
  wkhtmltopdf,
  nixosTests,
  fetchFromGitHub,
  fetchhg,
  addons ? [ ],
}:

let
  odoo_version = "19.0";
  odoo_release = "latest";

  addonsPythonDeps = lib.concatMap (addon: addon.propagatedBuildInputs or [ ]) addons;

  python = python312.override {
    self = python;
    packageOverrides = pythonFinal: pythonPrev: {
      # Overrides específicos que não estão no nixpkgs global
      rlPyCairo = pythonPrev.buildPythonPackage {
        pname = "rlPyCairo";
        version = "0.4.0";
        pyproject = true;
        src = fetchFromGitHub {
          owner = "MrBitBucket";
          repo = "rlPyCairo-mirror";
          rev = "2aeda5a9f53361767e3af9f4d0af05633dc81116";
          hash = "sha256-9jAKmYwOkyqbXlK4Q0TO9Fc0jTebaShhyo1/NEroFzE=";
        };
        build-system = [ pythonPrev.setuptools ];
        dependencies = [ pythonPrev.pycairo pythonPrev.freetype-py ];
      };

      pypdf2 = pythonPrev.pypdf2.overrideAttrs (old: rec {
        version = "2.12.1";
        src = fetchFromGitHub {
          owner = "py-pdf";
          repo = "PyPDF2";
          rev = version;
          hash = "sha256-51fnnu6T/SOcSK+yVAAugPN7mjCEqhy6nnpNP4ZTLk8=";
        };
        doCheck = false;
      } );
    };
  };
in
python.pkgs.buildPythonApplication rec {
  pname = "odoo";
  version = "${odoo_version}.${odoo_release}";
  pyproject = true;

  src = fetchzip {
    url = "https://nightly.odoo.com/${odoo_version}/nightly/src/odoo_${version}.zip";
    name = "odoo-${version}";
    hash = "sha256-4AM0XDQLa3h11oNmsof7m3S0mf40SatjOxZl87TT1KE=";
  };

  postPatch = ''
    substituteInPlace odoo/service/server.py \
      --replace-fail 'sys.argv[0]' "'${placeholder "out"}/bin/.odoo-wrapped'"
  '';

  makeWrapperArgs = [
    "--prefix"
    "PATH"
    ":"
    (lib.makeBinPath [ wkhtmltopdf rtlcss ])

        # Adiciona o site-packages do python com todas as dependências no PYTHONPATH
    "--prefix"
    "PYTHONPATH"
    ":"
    (python.pkgs.makePythonPath (with python.pkgs; [
      erpbrasil-assinatura
      erpbrasil-base
      erpbrasil-transmissao
      erpbrasil-edoc
      brazilcep
      brazilfiscalreport
      nfelib
      num2words
      openupgradelib
      email-validator
      fsspec
      phonenumbers
      workalendar
      python-magic
      python-dateutil
      pypdf2
      pyjwt
      transitions
    ] ++ addonsPythonDeps))
  ];

  build-system = with python.pkgs; [ setuptools distutils ];

  dependencies = with python.pkgs; [
    # Dependências padrão do Odoo
    asn1crypto babel cbor2 chardet cryptography docutils freezegun geoip2 gevent greenlet
    idna jinja2 libsass lxml lxml-html-clean markupsafe num2words ofxparse openpyxl passlib
    pillow polib psutil psycopg2 pyopenssl pypdf2 pyserial python-dateutil python-ldap
    python-stdnum pytz pyusb qrcode reportlab rlPyCairo requests rjsmin urllib3 vobject
    werkzeug xlrd xlsxwriter xlwt zeep

    # Pacotes erpbrasil-* diretamente no escopo do python
    erpbrasil-assinatura
    erpbrasil-base
    erpbrasil-transmissao
    erpbrasil-edoc

    # Outras dependências da localização ou OCA
    num2words           # l10n_br
    brazilcep           # l10n_br
    brazilfiscalreport  # l10n_br
    nfelib              # l10n_br
    email-validator     # l10n_br
    fsspec              # fs_storage
    openupgradelib      # l10n_br_hr_ressources
    phonenumbers        # l10n_br
    workalendar         # l10n_br
    python-magic        # DMS
    python-dateutil     # hr_employee_relative
    pyjwt               # onlyoffice-odoo
    pypdf2
    transitions
  ] ++ addonsPythonDeps;


  dontStrip = true;

  passthru = {
    updateScript = ./update.sh;
    tests = { inherit (nixosTests ) odoo19 odoo19-multiprocess; };
  };

  meta = {
    description = "Open Source ERP and CRM";
    homepage = "https://www.odoo.com/";
    license = lib.licenses.lgpl3Only;
    maintainers = with lib.maintainers; [ mkg20001 siriobalmelli ];
  };
}

