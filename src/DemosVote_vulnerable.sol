// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

contract DemosVote {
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
    Scrutin public scrutin;
    mapping(address => Electeur) public electeurs;
    mapping(uint => Resultat) public resultats;
    uint public totalVotes;

    event ScrutinCree(string question, uint dateDebut, uint dateFin);
    event ElecteurInscrit(address compte);
    event VoteExprime(address compte, uint indexOption);
    event ResultatFinal(string gagnant, uint nombreVotes);

    constructor() {
        administrateur = msg.sender;
    }

    function creerScrutin(
        string memory question,
        string[] memory options,
        uint dureeHeures
    ) public {
        scrutin.question = question;
        scrutin.options = options;
        scrutin.dateDebut = block.timestamp;
        scrutin.dateFin = block.timestamp + dureeHeures * 1 hours;
        scrutin.estActif = true;
        scrutin.createur = msg.sender;

        for (uint i = 0; i < options.length; i++) {
            resultats[i].nombreVotes = 0;
        }

        emit ScrutinCree(question, scrutin.dateDebut, scrutin.dateFin);
    }

    function cloturerScrutin() public {
        scrutin.estActif = false;
        uint indexGagnant = 0;
        uint maxVotes = 0;
        for (uint i = 0; i < scrutin.options.length; i++) {
            if (resultats[i].nombreVotes > maxVotes) {
                maxVotes = resultats[i].nombreVotes;
                indexGagnant = i;
            }
        }
        emit ResultatFinal(scrutin.options[indexGagnant], maxVotes);
    }

    function prolongerVote(uint nouvellesHeures) public {
        scrutin.dateFin = block.timestamp + nouvellesHeures * 1 hours;
    }

    function inscrireElecteur(address compte) public {
        electeurs[compte].estInscrit = true;
        electeurs[compte].aVote = false;
        emit ElecteurInscrit(compte);
    }

    function desinscrireElecteur(address compte) public {
        delete electeurs[compte];
    }

    function voter(uint indexOption) public {
        require(scrutin.estActif, "Le scrutin n'est pas actif");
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

    function modifierAdministrateur(address nouveauAdmin) public {
        administrateur = nouveauAdmin;
    }

    function annulerScrutin() public {
        scrutin.estActif = false;
    }
}
