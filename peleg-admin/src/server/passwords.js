const { pbkdf2, randomBytes } = require('node:crypto');

const iterations = 600000;

exports('HashWebPassword', (password, reply) => {
    if (typeof password !== 'string' || typeof reply !== 'function') return;
    if (Buffer.byteLength(password, 'utf8') < 12 || Buffer.byteLength(password, 'utf8') > 256) {
        reply(null);
        return;
    }

    const salt = randomBytes(16);
    pbkdf2(password, salt, iterations, 32, 'sha256', (error, digest) => {
        setImmediate(() => {
            reply(error ? null : ['$peleg-pbkdf2', iterations, salt.toString('hex'), digest.toString('hex')].join('$'));
        });
    });
});
