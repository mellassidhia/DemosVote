// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

contract DemosVoteSecurise {
    struct Scrutin {
        string question;
        string[] options;
        uint dateDebut;
        uint dateFin;
        bool estActif;
        address createur;
    }

    struct Electeur {
        bool estInscrit;
        bool aVote;
        uint voteChoisi;
    }

    struct Resultat {
        uint nombreVotes;
    }

    address public administrateur;
    address public adminPropose;          
    Scrutin public scrutin;
    bool public scrutinCree;              
    bool public finalise;
    bool public annule;
    mapping(address => Electeur) public electeurs;
    mapping(uint => Resultat) public resultats;
    uint public totalVotes;

    event ScrutinCree(string question, uint dateDebut, uint dateFin);
    event ElecteurInscrit(address compte);
    event ElecteurDesinscrit(address compte);
    event VoteExprime(address compte, uint indexOption);
    event ResultatFinal(string gagnant, uint nombreVotes);
    event ScrutinProlonge(uint nouvelleDateFin);
    event ScrutinAnnule();
    event AdminPropose(address propose);
    event AdminChange(address ancien, address nouveau);

    modifier seulAdmin() {
        require(msg.sender == administrateur, "Reserve a l'admin");
        _;
    }

    constructor() {
        administrateur = msg.sender;
    }

    function creerScrutin(
        string memory question,
        string[] memory options,
        uint dureeHeures
    ) public seulAdmin {
        require(!scrutinCree, "Scrutin deja cree");
        require(options.length >= 2 && options.length <= 20, "2 a 20 options");
        require(dureeHeures >= 1 && dureeHeures <= 720, "Duree invalide");
        for (uint i = 0; i < options.length; i++) {
            require(bytes(options[i]).length > 0, "Option vide");
            for (uint j = i + 1; j < options.length; j++) {
                require(
                    keccak256(bytes(options[i])) != keccak256(bytes(options[j])),
                    "Options dupliquees"
                );
            }
        }

        scrutinCree = true;
        scrutin.question = question;
        scrutin.options = options;
        scrutin.dateDebut = block.timestamp;
        scrutin.dateFin = block.timestamp + dureeHeures * 1 hours;
        scrutin.estActif = true;
        scrutin.createur = msg.sender;

        emit ScrutinCree(question, scrutin.dateDebut, scrutin.dateFin);
    }

    function cloturerScrutin() public {
        require(scrutinCree, "Aucun scrutin");
        require(!annule, "Scrutin annule");
        require(!finalise, "Deja cloture");
        require(block.timestamp > scrutin.dateFin, "Pas encore termine");

        finalise = true;
        scrutin.estActif = false;

        uint indexGagnant = 0;
        uint maxVotes = 0;
        bool egalite = false;
        for (uint i = 0; i < scrutin.options.length; i++) {
            uint v = resultats[i].nombreVotes;
            if (v > maxVotes) {
                maxVotes = v;
                indexGagnant = i;
                egalite = false;
            } else if (v == maxVotes && v > 0) {
                egalite = true;
            }
        }

        if (maxVotes == 0) {
            emit ResultatFinal("Aucun vote", 0);
        } else if (egalite) {
            emit ResultatFinal("Egalite", maxVotes);
        } else {
            emit ResultatFinal(scrutin.options[indexGagnant], maxVotes);
        }
    }

    function prolongerVote(uint heuresSupplementaires) public seulAdmin {
        require(scrutin.estActif && !annule && !finalise, "Scrutin inactif");
        require(block.timestamp <= scrutin.dateFin, "Vote deja termine");
        require(
            heuresSupplementaires >= 1 && heuresSupplementaires <= 24,
            "Extension invalide"
        );
        uint nouvelleFin = scrutin.dateFin + heuresSupplementaires * 1 hours;
        require(nouvelleFin - scrutin.dateDebut <= 30 days, "Duree max depassee");
        scrutin.dateFin = nouvelleFin;
        emit ScrutinProlonge(nouvelleFin);
    }

    function inscrireElecteur(address compte) public seulAdmin {
        require(!finalise && !annule, "Scrutin termine");
        require(!scrutinCree || block.timestamp <= scrutin.dateFin, "Inscriptions closes");
        require(compte != address(0), "Adresse nulle");
        require(!electeurs[compte].estInscrit, "Deja inscrit");
        electeurs[compte].estInscrit = true;
        emit ElecteurInscrit(compte);
    }

    function desinscrireElecteur(address compte) public seulAdmin {
        require(electeurs[compte].estInscrit, "Non inscrit");
        require(!electeurs[compte].aVote, "A deja vote");
        delete electeurs[compte];
        emit ElecteurDesinscrit(compte);
    }

    function voter(uint indexOption) public {
        require(scrutinCree && scrutin.estActif, "Le scrutin n'est pas actif");
        require(block.timestamp >= scrutin.dateDebut, "Vote pas encore ouvert");
        require(block.timestamp <= scrutin.dateFin, "Vote ferme");
        require(electeurs[msg.sender].estInscrit, "Non inscrit");
        require(!electeurs[msg.sender].aVote, "A deja vote");
        require(indexOption < scrutin.options.length, "Option invalide");

        electeurs[msg.sender].aVote = true;
        electeurs[msg.sender].voteChoisi = indexOption;
        resultats[indexOption].nombreVotes += 1;
        totalVotes += 1;

        emit VoteExprime(msg.sender, indexOption);
    }

    function obtenirResultat(uint indexOption) public view returns (uint) {
        return resultats[indexOption].nombreVotes;
    }

    function obtenirQuestion() public view returns (string memory) {
        return scrutin.question;
    }

    function obtenirOptions() public view returns (string[] memory) {
        return scrutin.options;
    }

    function modifierAdministrateur(address nouveauAdmin) public seulAdmin {
        require(nouveauAdmin != address(0), "Adresse nulle");
        adminPropose = nouveauAdmin;
        emit AdminPropose(nouveauAdmin);
    }

    function accepterAdministrateur() public {
        require(msg.sender == adminPropose, "Non propose");
        emit AdminChange(administrateur, msg.sender);
        administrateur = msg.sender;
        adminPropose = address(0);
    }

    function annulerScrutin() public seulAdmin {
        require(scrutinCree && scrutin.estActif && !finalise, "Annulation impossible");
        require(totalVotes == 0, "Annulation impossible");
        annule = true;
        scrutin.estActif = false;
        emit ScrutinAnnule();
    }
}
